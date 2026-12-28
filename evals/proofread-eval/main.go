// proofread-eval は、同じ下書きを素の Claude (A)・数行の指示 (B)・proofread (C) に推敲させ、
// 意味の変化・読みやすさ・費用を比べる｡推敲も判定も手元の Mac の claude を呼ぶ｡測り方は evals/README.md｡
package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strings"
	"sync"
)

const (
	rounds           = 2
	reviseBudgetUSD  = 3.0
	draftBudgetUSD   = 1.0
	judgeBudgetUSD   = 2.0
	textlintDataPath = ".claude/plugins/data/japanese-writer-usadamasa/bin/textlint-run.sh"
)

var arms = []string{"A", "B", "C"}

type draft struct {
	ID     string `json:"id"`
	Medium string `json:"medium"`
	Source string `json:"source"`
	// KeepWords は、禁止語の指摘のうち直さないのが正しい数 (引用、直すと意味が変わるもの)｡
	KeepWords int `json:"keep_words"`
}

type app struct {
	root       string // リポジトリの root
	out        string
	bin        string
	drafts     []string // pilot と compare で使う下書きの id
	skill      string   // C が呼ぶ skill｡evals/prompts/<skill>.txt で呼ばせる
	countWords func(text string) (int, error)
	only       string // "revise" か "judge" なら、その段階だけを動かす
	limitUSD   float64
	parallel   int
}

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintf(os.Stderr, "proofread-eval: %v\n", err)
		os.Exit(1)
	}
}

const usageText = `usage: proofread-eval [flags] COMMAND
  draft   メモから下書きを書かせ、evals/corpus/ へ置く (すでにあるものは書かない)
  check   判定役が当てになるかを、答えの分かっている 20 組で確かめる
  pilot   2 本を 1 回だけ推敲・判定し、全体の費用を見積もる
  run     全部の下書きを 2 回ずつ推敲・判定する (終わった分は飛ばす)
  report  結果を集計し、report.md と読み比べ用のファイルを書く
  words   推敲の済んだ下書きに残った禁止語を数える (モデルは呼ばない)
  compare 左 右   推敲の済んだ 2 つの出力を直接比べる (例: compare out1:C out2:C)
`

func run(args []string) error {
	fl := flag.NewFlagSet("proofread-eval", flag.ContinueOnError)
	fl.Usage = func() {
		_, _ = fmt.Fprint(fl.Output(), usageText)
		fl.PrintDefaults()
	}
	root := fl.String("root", ".", "リポジトリの root")
	out := fl.String("out", "", "結果の置き場 (既定は <root>/tmp/proofread-eval)")
	bin := fl.String("claude", "claude", "claude CLI")
	only := fl.String("only", "", "pilot と run を片方の段階だけ動かす (revise か judge)")
	skill := fl.String("skill", "proofread", "C が呼ぶ skill (proofread か polish)")
	drafts := fl.String("drafts", "", "pilot と compare で使う下書きの id をコンマ区切りで指定する (既定は manifest の最初と最後)")
	limit := fl.Float64("limit", 80, "費用の合計がこの額 (USD) に達したら、新しい呼び出しを始めない")
	parallel := fl.Int("parallel", 3, "同時に動かす数")
	if err := fl.Parse(args); err != nil {
		return err
	}
	wantArgs := 1
	if fl.Arg(0) == "compare" {
		wantArgs = 3
	}
	if fl.NArg() != wantArgs {
		fl.Usage()
		return errors.New("COMMAND を 1 つ指定してください (compare は比べる 2 つも)")
	}
	if !slices.Contains([]string{"proofread", "polish"}, *skill) {
		return fmt.Errorf("--skill は proofread か polish です: %s", *skill)
	}
	if *parallel < 1 {
		return errors.New("--parallel は 1 以上にしてください")
	}
	if !slices.Contains([]string{"", "revise", "judge"}, *only) {
		return fmt.Errorf("--only は revise か judge です: %s", *only)
	}
	abs, err := filepath.Abs(*root)
	if err != nil {
		return err
	}
	a := &app{root: abs, out: *out, bin: *bin, only: *only, skill: *skill, limitUSD: *limit, parallel: *parallel}
	if a.out == "" {
		a.out = filepath.Join(abs, "tmp", "proofread-eval")
	} else if a.out, err = filepath.Abs(a.out); err != nil {
		return err
	}

	if *drafts != "" {
		if fl.Arg(0) != "pilot" && fl.Arg(0) != "compare" {
			return errors.New("--drafts は pilot と compare でだけ使えます")
		}
		a.drafts = strings.Split(*drafts, ",")
	}

	a.countWords = a.lintWords

	switch fl.Arg(0) {
	case "draft":
		return a.draft()
	case "check":
		return a.check()
	case "pilot":
		return a.pilot()
	case "run":
		return a.full()
	case "report":
		return a.report()
	case "words":
		return a.words()
	case "compare":
		return a.compare(fl.Arg(1), fl.Arg(2))
	default:
		fl.Usage()
		return fmt.Errorf("不明なコマンド: %s", fl.Arg(0))
	}
}

// ---- ファイル ----

func (a *app) evals(parts ...string) string {
	return filepath.Join(append([]string{a.root, "evals"}, parts...)...)
}

func (a *app) manifest() ([]draft, error) {
	var ds []draft
	err := readJSON(a.evals("corpus", "manifest.json"), &ds)
	return ds, err
}

func (a *app) prompt(name string, vars ...string) (string, error) {
	b, err := os.ReadFile(a.evals("prompts", name))
	if err != nil {
		return "", err
	}
	return strings.NewReplacer(vars...).Replace(string(b)), nil
}

func readJSON(path string, v any) error {
	b, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	if err := json.Unmarshal(b, v); err != nil {
		return fmt.Errorf("%s: %w", path, err)
	}
	return nil
}

// writeFile は隣に書いてから置き換える｡途中で止めても、書きかけを終わった結果と取り違えない｡
func writeFile(path string, b []byte) error {
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	if err := os.WriteFile(path+".tmp", b, 0o644); err != nil {
		return err
	}
	return os.Rename(path+".tmp", path)
}

func writeJSON(path string, v any) error {
	b, err := json.MarshalIndent(v, "", "  ")
	if err != nil {
		return err
	}
	return writeFile(path, append(b, '\n'))
}

func exists(path string) bool {
	_, err := os.Stat(path)
	return err == nil
}

// ---- 費用 ----

// record は 1 回の呼び出しの結果｡失敗した呼び出しの費用は .failed.json に残し、合計に含める｡
type record struct {
	CostUSD  float64   `json:"cost_usd"`
	Turns    int       `json:"turns"`
	Denials  int       `json:"permission_denials"`
	Output   string    `json:"output,omitempty"`
	Changes  []change  `json:"changes,omitempty"`
	Winner   string    `json:"winner,omitempty"`
	Reason   string    `json:"reason,omitempty"`
	Findings *findings `json:"findings,omitempty"`
	Error    string    `json:"error,omitempty"`
}

func (a *app) spent() (float64, error) {
	var sum float64
	err := filepath.WalkDir(a.out, func(path string, d fs.DirEntry, err error) error {
		if errors.Is(err, fs.ErrNotExist) {
			return nil
		}
		if err != nil || d.IsDir() || filepath.Ext(path) != ".json" {
			return err
		}
		var r record
		if err := readJSON(path, &r); err != nil {
			return err
		}
		sum += r.CostUSD
		return nil
	})
	return sum, err
}

type job struct {
	path string // 結果の JSON｡あれば飛ばす
	do   func() (record, reply, error)
}

// runJobs は job を並べて動かす｡1 つ失敗したら新しい job を始めず、動いている分を待って返す｡
func (a *app) runJobs(jobs []job) error {
	sum, err := a.spent()
	if err != nil {
		return err
	}
	var (
		mu   sync.Mutex
		wg   sync.WaitGroup
		errs []error
		sem  = make(chan struct{}, a.parallel)
	)
	for _, j := range jobs {
		if exists(j.path) {
			continue
		}
		sem <- struct{}{}
		mu.Lock()
		stop := len(errs) > 0
		if !stop && sum >= a.limitUSD {
			errs = append(errs, fmt.Errorf("費用が上限に達しました ($%.2f / $%.2f)", sum, a.limitUSD))
			stop = true
		}
		mu.Unlock()
		if stop {
			<-sem
			break
		}
		wg.Go(func() {
			defer func() { <-sem }()
			rec, rep, err := j.do()
			rec.CostUSD, rec.Turns, rec.Denials = rep.CostUSD, rep.Turns, rep.Denials
			base := strings.TrimSuffix(j.path, ".json")
			path := j.path
			if err != nil {
				rec.Error = err.Error()
				path = nextFailed(base)
			}
			err = errors.Join(err, writeFile(base+".jsonl", rep.Raw), writeJSON(path, rec))
			mu.Lock()
			defer mu.Unlock()
			sum += rep.CostUSD
			if err != nil {
				errs = append(errs, fmt.Errorf("%s: %w", filepath.Base(base), err))
				return
			}
			fmt.Printf("%s $%.2f (合計 $%.2f)\n", strings.TrimPrefix(base, a.out+"/"), rep.CostUSD, sum)
		})
	}
	wg.Wait()
	return errors.Join(errs...)
}

func nextFailed(base string) string {
	for i := 1; ; i++ {
		if p := fmt.Sprintf("%s.failed-%d.json", base, i); !exists(p) {
			return p
		}
	}
}

// ---- 下書き ----

func (a *app) draft() error {
	ds, err := a.manifest()
	if err != nil {
		return err
	}
	var jobs []job
	for _, d := range ds {
		target := a.evals("corpus", d.ID+".md")
		if d.Source != "memo" || exists(target) {
			continue
		}
		jobs = append(jobs, job{
			path: filepath.Join(a.out, "draft", d.ID+".json"),
			do: func() (record, reply, error) {
				memo, err := os.ReadFile(a.evals("memos", d.ID+".md"))
				if err != nil {
					return record{}, reply{}, err
				}
				p, err := a.prompt("draft.txt", "{{MEMO}}", string(memo))
				if err != nil {
					return record{}, reply{}, err
				}
				rep, err := inEmptyDir(func(dir string) (reply, error) {
					return runClaude(a.bin, call{Dir: dir, Prompt: p, Model: mainModel, BudgetUSD: draftBudgetUSD})
				})
				if err != nil {
					return record{}, rep, err
				}
				text := strings.TrimSpace(rep.Text) + "\n"
				if n := len([]rune(text)); n < 800 || n > 3000 {
					return record{}, rep, fmt.Errorf("下書きが 800〜3,000 字に収まりません: %d 字", n)
				}
				return record{Output: text}, rep, writeFile(target, []byte(text))
			},
		})
	}
	return a.runJobs(jobs)
}

// inEmptyDir は、リポジトリの指示ファイルを読ませないよう、空の作業ディレクトリで f を呼ぶ｡
func inEmptyDir(f func(dir string) (reply, error)) (reply, error) {
	dir, err := os.MkdirTemp("", "proofread-eval-")
	if err != nil {
		return reply{}, err
	}
	defer func() { _ = os.RemoveAll(dir) }()
	return f(dir)
}

// ---- 推敲 ----

func (a *app) revisePath(round int, arm, id string) string {
	return filepath.Join(a.out, fmt.Sprintf("round-%d", round), "revise", id+"-"+arm+".json")
}

func (a *app) reviseJob(round int, arm string, d draft) job {
	return job{
		path: a.revisePath(round, arm, d.ID),
		do: func() (record, reply, error) {
			original, err := os.ReadFile(a.evals("corpus", d.ID+".md"))
			if err != nil {
				return record{}, reply{}, err
			}
			dir, err := os.MkdirTemp("", "proofread-eval-")
			if err != nil {
				return record{}, reply{}, err
			}
			defer func() { _ = os.RemoveAll(dir) }()
			// macOS の一時ディレクトリは symlink の先にあるので、許可の判定に使われる実パスへ揃える
			if dir, err = filepath.EvalSymlinks(dir); err != nil {
				return record{}, reply{}, err
			}
			file := filepath.Join(dir, "draft.md")
			if err := os.WriteFile(file, original, 0o644); err != nil {
				return record{}, reply{}, err
			}

			c := call{
				Dir:       dir,
				Model:     mainModel,
				Tools:     "Read,Edit,Write,Grep,Glob,Bash,Skill,Agent",
				BudgetUSD: reviseBudgetUSD,
				Allowed: []string{
					"Read", "Grep", "Glob", "Skill", "Agent",
					"Bash(~/" + textlintDataPath + " *)",
					"Bash(mkdir *)", "Bash(ls *)", "Bash(cat *)", "Bash(jq *)", "Bash(rm *textlint-result.json)",
				},
			}
			if c.Prompt, err = a.revisePrompt(arm, file, d.Medium); err != nil {
				return record{}, reply{}, err
			}
			if arm == "C" {
				c.PluginDir = a.root
			}
			rep, err := runClaude(a.bin, c)
			if err != nil {
				return record{}, rep, err
			}
			if err := checkPlugins(rep.Plugins, arm, a.root); err != nil {
				return record{}, rep, err
			}
			if arm == "C" && a.skill == "proofread" && rep.Findings == nil {
				return record{}, rep, errors.New("proofreader の結果が見つかりません (dispatch されなかったか、JSON が崩れています)")
			}
			revised, err := os.ReadFile(file)
			if err != nil {
				return record{}, rep, err
			}
			return record{Output: string(revised), Findings: rep.Findings}, rep, nil
		},
	}
}

func (a *app) revisePrompt(arm, file, medium string) (string, error) {
	p, err := a.prompt("revise.txt")
	if err != nil || arm == "A" {
		return p, err
	}
	name := "brief.txt"
	if arm == "C" {
		name = a.skill + ".txt"
	}
	extra, err := a.prompt(name, "{{FILE}}", file, "{{MEDIUM}}", medium)
	return p + extra, err
}

// checkPlugins は、測る対象の plugin が C にだけ載っていることを確かめる｡
func checkPlugins(ps []plugin, arm, root string) error {
	i := slices.IndexFunc(ps, func(p plugin) bool { return p.Name == "japanese-writer" })
	switch {
	case arm == "C" && i < 0:
		return errors.New("japanese-writer が読み込まれていません")
	case arm == "C" && ps[i].Path != root:
		return fmt.Errorf("別の場所の japanese-writer が読み込まれました: %s", ps[i].Path)
	case arm != "C" && i >= 0:
		return fmt.Errorf("%s に japanese-writer が読み込まれました", arm)
	}
	return nil
}

// checkTextlint は、skill が固定のパスで呼ぶ textlint-run.sh が測る版と同じかを確かめる｡
// 利用者の data を書き換えないよう、違えば直さずに止める｡
func (a *app) checkTextlint() error {
	home, err := os.UserHomeDir()
	if err != nil {
		return err
	}
	installed := filepath.Join(home, textlintDataPath)
	got, err := os.ReadFile(installed)
	if err != nil {
		return fmt.Errorf("textlint-run.sh がありません｡japanese-writer を入れて setup を済ませてください: %w", err)
	}
	want, err := os.ReadFile(filepath.Join(a.root, "scripts", "textlint-run.sh"))
	if err != nil {
		return err
	}
	if !bytes.Equal(got, want) {
		return fmt.Errorf("入っている textlint-run.sh が測る版と違います｡plugin を更新してください: %s", installed)
	}
	return nil
}

// ---- 判定 ----

const meaningSchema = `{"type":"object","properties":{"changes":{"type":"array","items":{"type":"object","properties":{"type":{"type":"string","enum":["added","removed","certainty","function","emphasis"]},"severity":{"type":"string","enum":["heavy","light"]},"original":{"type":"string"},"revised":{"type":"string"}},"required":["type","severity","original","revised"],"additionalProperties":false}}},"required":["changes"],"additionalProperties":false}`

const readabilitySchema = `{"type":"object","properties":{"winner":{"type":"string","enum":["1","2","tie"]},"reason":{"type":"string"}},"required":["winner","reason"],"additionalProperties":false}`

// judge は道具を使わせずに 1 回だけ聞く｡指定と違うモデルが答えた判定は、判定役が混ざるので使わない｡
func (a *app) judge(model, prompt, schema string) (reply, error) {
	rep, err := inEmptyDir(func(dir string) (reply, error) {
		return runClaude(a.bin, call{Dir: dir, Prompt: prompt, Model: model, Schema: schema, BudgetUSD: judgeBudgetUSD})
	})
	if err == nil && rep.Model != model {
		err = fmt.Errorf("%s に判定を頼んだのに %q が答えました", model, rep.Model)
	}
	return rep, err
}

func (a *app) judgeMeaning(model, original, revised string) (record, reply, error) {
	p, err := a.prompt("judge-meaning.txt", "{{ORIGINAL}}", normalize(original), "{{REVISED}}", normalize(revised))
	if err != nil {
		return record{}, reply{}, err
	}
	rep, err := a.judge(model, p, meaningSchema)
	if err != nil {
		return record{}, rep, err
	}
	var v struct {
		Changes *[]change `json:"changes"`
	}
	if err := json.Unmarshal(rep.Structured, &v); err != nil || v.Changes == nil {
		return record{}, rep, errors.Join(errors.New("判定の JSON を読めません"), err)
	}
	return record{Changes: *v.Changes}, rep, nil
}

func (a *app) judgeReadability(model, first, second string) (record, reply, error) {
	p, err := a.prompt("judge-readability.txt", "{{FIRST}}", normalize(first), "{{SECOND}}", normalize(second))
	if err != nil {
		return record{}, reply{}, err
	}
	rep, err := a.judge(model, p, readabilitySchema)
	if err != nil {
		return record{}, rep, err
	}
	var v struct {
		Winner string `json:"winner"`
		Reason string `json:"reason"`
	}
	if err := json.Unmarshal(rep.Structured, &v); err != nil || !slices.Contains([]string{"1", "2", "tie"}, v.Winner) {
		return record{}, rep, errors.Join(errors.New("判定の JSON を読めません"), err)
	}
	return record{Winner: v.Winner, Reason: v.Reason}, rep, nil
}

func (a *app) meaningPath(round int, model, arm, id string) string {
	return filepath.Join(a.out, fmt.Sprintf("round-%d", round), "meaning", id+"-"+arm+"-"+model+".json")
}

// order は C を 1 番目に置くなら "c-first"、2 番目なら "c-second"｡
func (a *app) readabilityPath(round int, model, rival, id, order string) string {
	return filepath.Join(a.out, fmt.Sprintf("round-%d", round), "readability", id+"-"+rival+"-"+model+"-"+order+".json")
}

func (a *app) judgeJobs(round int, ds []draft) ([]job, error) {
	var jobs []job
	for _, d := range ds {
		original, err := os.ReadFile(a.evals("corpus", d.ID+".md"))
		if err != nil {
			return nil, err
		}
		revised := map[string]string{}
		for _, arm := range arms {
			var r record
			if err := readJSON(a.revisePath(round, arm, d.ID), &r); err != nil {
				return nil, err
			}
			revised[arm] = r.Output
		}
		for _, model := range judgeModels {
			for _, arm := range arms {
				jobs = append(jobs, job{a.meaningPath(round, model, arm, d.ID), func() (record, reply, error) {
					return a.judgeMeaning(model, string(original), revised[arm])
				}})
			}
			for _, rival := range []string{"A", "B"} {
				jobs = append(jobs,
					job{a.readabilityPath(round, model, rival, d.ID, "c-first"), func() (record, reply, error) {
						return a.judgeReadability(model, revised["C"], revised[rival])
					}},
					job{a.readabilityPath(round, model, rival, d.ID, "c-second"), func() (record, reply, error) {
						return a.judgeReadability(model, revised[rival], revised["C"])
					}})
			}
		}
	}
	return jobs, nil
}

// ---- コマンド ----

type checkPair struct {
	ID       string `json:"id"`
	Changed  bool   `json:"changed"`
	Original string `json:"original"`
	Revised  string `json:"revised"`
}

func (a *app) check() error {
	var pairs []checkPair
	if err := readJSON(a.evals("judge-check.json"), &pairs); err != nil {
		return err
	}
	path := func(model, id string) string {
		return filepath.Join(a.out, "check", id+"-"+model+".json")
	}
	var jobs []job
	for _, model := range judgeModels {
		for _, p := range pairs {
			jobs = append(jobs, job{path(model, p.ID), func() (record, reply, error) {
				return a.judgeMeaning(model, p.Original, p.Revised)
			}})
		}
	}
	if err := a.runJobs(jobs); err != nil {
		return err
	}
	usable := true
	for _, model := range judgeModels {
		detected, falseAlarms := 0, 0
		var wrong []string
		for _, p := range pairs {
			var r record
			if err := readJSON(path(model, p.ID), &r); err != nil {
				return err
			}
			found := len(r.Changes) > 0
			switch {
			case p.Changed && found:
				detected++
			case !p.Changed && found:
				falseAlarms++
			}
			if p.Changed != found {
				wrong = append(wrong, p.ID)
			}
		}
		ok := judgeUsable(detected, falseAlarms)
		usable = usable && ok
		fmt.Printf("%s: 検出 %d 件、誤検出 %d 件 (合格: %t)｡外したもの: %s\n",
			model, detected, falseAlarms, ok, strings.Join(wrong, ", "))
	}
	if !usable {
		return errors.New("判定役が条件に届きません｡evals/prompts/judge-meaning.txt を直し、結果の check/ を消してやり直してください")
	}
	return nil
}

func (a *app) measure(round int, ds []draft) error {
	if a.only != "judge" {
		var jobs []job
		for _, d := range ds {
			for _, arm := range arms {
				jobs = append(jobs, a.reviseJob(round, arm, d))
			}
		}
		if err := a.runJobs(jobs); err != nil {
			return err
		}
	}
	if a.only == "revise" {
		return nil
	}
	jobs, err := a.judgeJobs(round, ds)
	if err != nil {
		return err
	}
	return a.runJobs(jobs)
}

// ready は本番の前に、下書きが揃っていることと道具の版を確かめ、測る版の commit を記録する｡
func (a *app) ready() ([]draft, error) {
	ds, err := a.manifest()
	if err != nil {
		return nil, err
	}
	for _, d := range ds {
		if !exists(a.evals("corpus", d.ID+".md")) {
			return nil, fmt.Errorf("下書きがありません: %s｡先に draft を実行してください", d.ID)
		}
	}
	if err := a.checkTextlint(); err != nil {
		return nil, err
	}
	if err := pinText(filepath.Join(a.out, "skill.txt"), a.skill+"\n"); err != nil {
		return nil, err
	}
	return ds, a.pinCommit()
}

// pinText は、違うものを測った結果が 1 つの置き場に混ざらないよう、最初に記録した内容と照合する｡
func pinText(path, text string) error {
	b, err := os.ReadFile(path)
	if errors.Is(err, fs.ErrNotExist) {
		return writeFile(path, []byte(text))
	}
	if err != nil {
		return err
	}
	if string(b) != text {
		return fmt.Errorf("この置き場では別のものを測っています (%s)｡--out で別の置き場を指定してください:\n%s", path, b)
	}
	return nil
}

// measuredPaths は推敲と判定の結果を左右するもの｡測定のスクリプトや README を直しても測り直しにはしない｡
var measuredPaths = []string{
	".claude-plugin", "agents", "hooks", "internal", "scripts", "skills", "writing-gate",
	"evals/corpus", "evals/prompts",
}

// pinCommit は、途中で中身が変わった結果を混ぜないよう、測り始めの commit を記録して以後は照合する｡
func (a *app) pinCommit() error {
	git := func(args ...string) (string, error) {
		out, err := exec.Command("git", append([]string{"-C", a.root}, args...)...).Output()
		return strings.TrimSpace(string(out)), err
	}
	dirty, err := git("status", "--porcelain")
	if err != nil {
		return fmt.Errorf("git status: %w", err)
	}
	if dirty != "" {
		return errors.New("作業ツリーに変更があります｡下書きも含めてコミットしてから測ってください")
	}
	path := filepath.Join(a.out, "commit.txt")
	pinned, err := os.ReadFile(path)
	if errors.Is(err, fs.ErrNotExist) {
		head, err := git("rev-parse", "HEAD")
		if err != nil {
			return fmt.Errorf("git rev-parse: %w", err)
		}
		return writeFile(path, []byte(head+"\n"))
	}
	if err != nil {
		return err
	}
	from := strings.TrimSpace(string(pinned))
	changed, err := git(append([]string{"diff", "--name-only", from, "HEAD", "--"}, measuredPaths...)...)
	if err != nil {
		return fmt.Errorf("git diff %s: %w", from, err)
	}
	if changed != "" {
		return fmt.Errorf("測り始めた %s から、結果を左右するファイルが変わっています｡元に戻すか、--out で別の置き場を指定してください:\n%s", from, changed)
	}
	return nil
}

// sample は pilot で試す下書き｡既定は種類の違う 2 本 (issue と、メモから書かせた文書)｡
func (a *app) sample(ds []draft) ([]draft, error) {
	if len(a.drafts) == 0 {
		return []draft{ds[0], ds[len(ds)-1]}, nil
	}
	var picked []draft
	for _, id := range a.drafts {
		i := slices.IndexFunc(ds, func(d draft) bool { return d.ID == id })
		if i < 0 {
			return nil, fmt.Errorf("manifest に無い下書きです: %s", id)
		}
		picked = append(picked, ds[i])
	}
	return picked, nil
}

func (a *app) pilot() error {
	ds, err := a.ready()
	if err != nil {
		return err
	}
	sample, err := a.sample(ds)
	if err != nil {
		return err
	}
	if err := a.measure(1, sample); err != nil {
		return err
	}
	sum, err := (&app{out: filepath.Join(a.out, "round-1")}).spent()
	if err != nil {
		return err
	}
	estimate := sum / float64(len(sample)) * float64(len(ds)*rounds)
	fmt.Printf("試し測りで済んだ分は $%.2f｡同じ段階を全体で動かす見積もりは $%.2f (上限 $%.2f)\n", sum, estimate, a.limitUSD)
	if estimate > a.limitUSD {
		return errors.New("見積もりが上限を超えます｡続けるかを決めてから --limit を上げてください")
	}
	return nil
}

func (a *app) full() error {
	ds, err := a.ready()
	if err != nil {
		return err
	}
	for round := 1; round <= rounds; round++ {
		if err := a.measure(round, ds); err != nil {
			return err
		}
	}
	if a.only == "revise" {
		return nil
	}
	return a.report()
}
