package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

func TestFoldOrders(t *testing.T) {
	tests := []struct {
		forward, backward string
		want              outcome
	}{
		{"1", "2", winC},
		{"2", "1", winX},
		{"1", "1", tie}, // いつも 1 番目を選ぶ判定役は、勝ちにも負けにも数えない
		{"tie", "2", tie},
	}
	for _, tt := range tests {
		if got := foldOrders(tt.forward, tt.backward); got != tt.want {
			t.Errorf("foldOrders(%q, %q) = %q, want %q", tt.forward, tt.backward, got, tt.want)
		}
	}
}

func TestJudgeTotalsBoundaries(t *testing.T) {
	pass := func(changesC, heavyC int, rateB, costC float64) []bool {
		tot := newTotals()
		tot.Changes["A"], tot.Changes["C"], tot.Heavy["C"] = 10, changesC, heavyC
		tot.Rates["A"], tot.Rates["B"] = 0.9, rateB
		tot.Cost["A"], tot.Cost["C"] = 2, costC
		var out []bool
		for _, v := range judgeTotals(tot) {
			out = append(out, v.Pass)
		}
		return out
	}
	tests := []struct {
		name string
		got  []bool
		want [3]bool
	}{
		{"ちょうど条件の値なら届く", pass(5, 1, 0.5, 6), [3]bool{true, true, true}},
		{"指摘が半分を超える", pass(6, 0, 0.5, 6), [3]bool{false, true, true}},
		{"重い指摘が 2 件ある", pass(2, 2, 0.5, 6), [3]bool{false, true, true}},
		{"B にだけ負け越す", pass(5, 1, 0.49, 6), [3]bool{true, false, true}},
		{"費用が 3 倍を超える", pass(5, 1, 0.5, 6.01), [3]bool{true, true, false}},
	}
	for _, tt := range tests {
		if [3]bool(tt.got) != tt.want {
			t.Errorf("%s: %v, want %v", tt.name, tt.got, tt.want)
		}
	}
}

func TestJudgeTotalsWords(t *testing.T) {
	for left, want := range map[int]bool{2: true, 3: false} {
		tot := newTotals()
		tot.Words, tot.OriginalWords = map[string]int{"C": left}, 10
		vs := judgeTotals(tot)
		if got := vs[len(vs)-1].Pass; got != want {
			t.Errorf("原文 10 件のうち %d 件残ったとき合否 = %t, want %t", left, got, want)
		}
	}
}

func TestChangedLines(t *testing.T) {
	original := "# 題\n\n一行目｡\n二行目｡\n三行目｡\n"
	tests := []struct {
		name, revised string
		want          float64
	}{
		{"句読点の字種と空行だけの違いは数えない", "# 題\n一行目。\n\n二行目。\n三行目。\n", 0},
		{"書き換えた行を数える", "# 題\n\n一行目。\n別の文。\n三行目。\n", 0.25},
		{"足しただけの行は数えない", "# 題\n\n前置き。\n一行目。\n二行目。\n三行目。\n", 0},
	}
	for _, tt := range tests {
		if got := changedLines(original, tt.revised); got != tt.want {
			t.Errorf("%s: %v, want %v", tt.name, got, tt.want)
		}
	}
}

func TestDecodeFindings(t *testing.T) {
	// proofreader.md を Read した結果には同じキーの例が行番号付きで載る｡検出結果と取り違えない
	doc := "33\t{\n34\t  \"tier1_applied\": [],\n35\t  \"tier2_proposals\": []\n36\t}"
	if f := decodeFindings(doc); f != nil {
		t.Errorf("手順書の例を結果として読んだ: %+v", f)
	}
	f := decodeFindings(`前置き {x} {"tier2_proposals": [{"category": "a"}], "tier3_warnings": [{"category": "b"}, {"category": "c"}]} 後書き`)
	if f == nil || len(f.Tier2) != 1 || len(f.Tier3) != 2 {
		t.Errorf("decodeFindings = %+v", f)
	}
}

func TestParseStreamRequiresResult(t *testing.T) {
	if _, err := parseStream([]byte(`{"type":"system","subtype":"init"}` + "\n")); err == nil {
		t.Error("途中で切れた出力を成功として扱った")
	}
	if _, err := parseStream([]byte(`{"type":"result","subtype":"error_max_budget_usd","is_error":true,"total_cost_usd":3}` + "\n")); err == nil {
		t.Error("費用の上限で止まった実行を成功として扱った")
	}
}

func TestJudgeRejectsAnotherModel(t *testing.T) {
	a := newTestApp(t)
	t.Setenv("FAKE_MODEL", "claude-opus-5-6")
	if _, _, err := a.judgeMeaning(judgeModels[0], "a", "b"); err == nil || !strings.Contains(err.Error(), "claude-opus-5-6") {
		t.Errorf("別のモデルの判定を受け取った: %v", err)
	}
}

func TestChildEnvDropsParentSession(t *testing.T) {
	got := strings.Join(childEnv([]string{
		"PATH=/bin", "CLAUDECODE=1", "CLAUDE_CODE_SESSION_ID=x", "CLAUDE_EFFORT=low", "CLAUDE_CONFIG_DIR=/c",
	}), " ")
	if want := "PATH=/bin CLAUDE_CONFIG_DIR=/c CLAUDE_CODE_DISABLE_AUTO_MEMORY=1"; got != want {
		t.Errorf("childEnv = %q, want %q", got, want)
	}
}

// newTestApp は、代役の claude と本物の prompts・下書きを使う一時のリポジトリを作る｡
func newTestApp(t *testing.T) *app {
	t.Helper()
	if _, err := exec.LookPath("jq"); err != nil {
		t.Fatal("jq が要ります")
	}
	root := t.TempDir()
	if err := os.CopyFS(filepath.Join(root, "evals", "prompts"), os.DirFS("../prompts")); err != nil {
		t.Fatal(err)
	}
	mustWrite := func(path, text string) {
		if err := writeFile(filepath.Join(root, path), []byte(text)); err != nil {
			t.Fatal(err)
		}
	}
	mustWrite("evals/corpus/manifest.json", `[{"id": "d1", "medium": "wiki", "source": "issue"}, {"id": "d2", "medium": "docs", "source": "issue"}]`)
	mustWrite("evals/corpus/d1.md", "本文 1\n")
	mustWrite("evals/corpus/d2.md", "本文 2\n")
	mustWrite("scripts/textlint-run.sh", "v1\n")
	mustWrite(".gitignore", "tmp/\n")
	home := t.TempDir()
	if err := writeFile(filepath.Join(home, textlintDataPath), []byte("v1\n")); err != nil {
		t.Fatal(err)
	}
	t.Setenv("HOME", home)
	t.Setenv("FAKE_LOG", filepath.Join(home, "calls.log"))
	for _, args := range [][]string{
		{"init", "-q"}, {"add", "."},
		{"-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false", "commit", "-qm", "t"},
	} {
		if out, err := exec.Command("git", append([]string{"-C", root}, args...)...).CombinedOutput(); err != nil {
			t.Fatalf("git %v: %v: %s", args, err, out)
		}
	}
	testdata, err := filepath.Abs("testdata")
	if err != nil {
		t.Fatal(err)
	}
	return &app{root: root, out: filepath.Join(root, "tmp", "out"), bin: filepath.Join(testdata, "fake-claude.sh"), skill: "proofread", limitUSD: 80, parallel: 4,
		countWords: func(text string) (int, error) { return strings.Count(text, "本文"), nil }}
}

func calls(t *testing.T) int {
	t.Helper()
	b, err := os.ReadFile(os.Getenv("FAKE_LOG"))
	if err != nil {
		t.Fatal(err)
	}
	return strings.Count(string(b), "\n")
}

func TestFullRunAndResume(t *testing.T) {
	a := newTestApp(t)
	if err := a.full(); err != nil {
		t.Fatal(err)
	}
	// 1 本 1 回につき推敲 3、意味 3、読みやすさ 2x2｡それを 2 本 x 2 回
	if got, want := calls(t), (3+3+4)*4; got != want {
		t.Errorf("呼び出し = %d 回, want %d", got, want)
	}
	b, err := os.ReadFile(filepath.Join(a.out, "report.md"))
	if err != nil {
		t.Fatal(err)
	}
	for _, want := range []string{
		"| 意味の変化 | C 0 件 (重い指摘 0 件)、A 4 件 | 届いた |",
		"| 読みやすさ | C の勝率は A に 75%、B に 75% | 届いた |", // d1 は全勝、d2 は並び順で割れて引き分け
		"| 費用 | C $2.00、A $0.40 | 届かない |",
		"| 残った禁止語 | C 4 件、原文 4 件 (A 4 件、B 4 件) | 届かない |",
		"| Tier 2: 段落分割 | 4 |",
		"| d1 | 0 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |",
	} {
		if !strings.Contains(string(b), want) {
			t.Errorf("report.md に %q がない:\n%s", want, b)
		}
	}

	// 欠けた 1 件だけをやり直す
	before := calls(t)
	if err := os.Remove(a.meaningPath(2, judgeModels[0], "B", "d2")); err != nil {
		t.Fatal(err)
	}
	if err := a.full(); err != nil {
		t.Fatal(err)
	}
	if got := calls(t) - before; got != 1 {
		t.Errorf("再開で %d 回呼んだ, want 1", got)
	}
}

func TestLimitStopsNewCalls(t *testing.T) {
	a := newTestApp(t)
	a.limitUSD, a.parallel = 0.3, 1
	if err := a.full(); err == nil || !strings.Contains(err.Error(), "上限") {
		t.Fatalf("err = %v", err)
	}
	// A 0.10、B 0.10、C 0.50 で上限を超え、4 回目は始めない
	if got := calls(t); got != 3 {
		t.Errorf("呼び出し = %d 回, want 3", got)
	}
}

func TestOnlyReviseLeavesJudgingForLater(t *testing.T) {
	a := newTestApp(t)
	a.only = "revise"
	if err := a.full(); err != nil {
		t.Fatal(err)
	}
	if got := calls(t); got != 3*4 {
		t.Errorf("推敲だけの呼び出し = %d 回, want %d", got, 3*4)
	}
	a.only = "judge"
	if err := a.full(); err != nil {
		t.Fatal(err)
	}
	if !exists(filepath.Join(a.out, "report.md")) {
		t.Error("判定まで終えたのに report.md がない")
	}
}

func TestReadyRejectsChangedInputsAndOldTextlint(t *testing.T) {
	a := newTestApp(t)
	if _, err := a.ready(); err != nil {
		t.Fatal(err)
	}
	commit := func(path string) {
		t.Helper()
		if err := writeFile(filepath.Join(a.root, path), []byte("changed\n")); err != nil {
			t.Fatal(err)
		}
		for _, args := range [][]string{
			{"add", "."},
			{"-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false", "commit", "-qm", "t"},
		} {
			if out, err := exec.Command("git", append([]string{"-C", a.root}, args...)...).CombinedOutput(); err != nil {
				t.Fatalf("git %v: %v: %s", args, err, out)
			}
		}
	}
	commit("evals/README.md")
	if _, err := a.ready(); err != nil {
		t.Errorf("結果に関わらない変更で止まった: %v", err)
	}
	commit("skills/proofread/SKILL.md")
	if _, err := a.ready(); err == nil {
		t.Error("測る skill が変わったのに止めなかった")
	}
	if err := writeFile(filepath.Join(os.Getenv("HOME"), textlintDataPath), []byte("v0\n")); err != nil {
		t.Fatal(err)
	}
	if err := a.checkTextlint(); err == nil {
		t.Error("版の違う textlint-run.sh を見逃した")
	}
}

func TestCorpusMatchesManifest(t *testing.T) {
	a := &app{root: "../.."}
	ds, err := a.manifest()
	if err != nil {
		t.Fatal(err)
	}
	if len(ds) != 15 {
		t.Errorf("下書き = %d 本, want 15", len(ds))
	}
	for _, d := range ds {
		path := a.evals("corpus", d.ID+".md")
		if d.Source == "memo" {
			path = a.evals("memos", d.ID+".md")
		}
		if !exists(path) {
			t.Errorf("%s がない", path)
		}
	}
}

func TestPilotUsesChosenDrafts(t *testing.T) {
	a := newTestApp(t)
	a.drafts = []string{"d2"}
	if err := a.pilot(); err != nil {
		t.Fatal(err)
	}
	if exists(a.revisePath(1, "C", "d1")) {
		t.Error("選んでいない d1 も推敲した")
	}
	var r record
	if err := readJSON(a.readabilityPath(1, judgeModels[0], "A", "d2", "c-first"), &r); err != nil {
		t.Fatal(err)
	}
	if r.Reason == "" {
		t.Error("判定の理由が残っていない")
	}

	a.drafts = []string{"d9"}
	if err := a.pilot(); err == nil || !strings.Contains(err.Error(), "d9") {
		t.Errorf("manifest に無い id で err = %v", err)
	}
}

func TestWordsLeftSubtractsKeepWordsPerDraft(t *testing.T) {
	a := newTestApp(t)
	for _, id := range []string{"d1", "d2"} {
		for round := 1; round <= rounds; round++ {
			// d1 は引用まで消し、d2 は 1 件残した
			output := map[string]string{"d1": "", "d2": "本文 本文"}[id]
			if err := writeJSON(a.revisePath(round, "C", id), record{Output: output}); err != nil {
				t.Fatal(err)
			}
		}
	}
	_, sum, err := a.wordsTable([]draft{{ID: "d1", KeepWords: 1}, {ID: "d2", KeepWords: 1}})
	if err != nil {
		t.Fatal(err)
	}
	if sum.left["C"] != 2 {
		t.Errorf("C に残った数 = %d, want 2", sum.left["C"])
	}
}

func TestCountWordsCountsOnlyPrh(t *testing.T) {
	got, err := countWords([]byte(`{"remaining_issues": [{"ruleId": "prh"}, {"ruleId": "ja-technical-writing/sentence-length"}]}`))
	if err != nil || got != 1 {
		t.Errorf("countWords = %d, %v", got, err)
	}
	if _, err := countWords([]byte(`{}`)); err == nil {
		t.Error("崩れた結果を 0 件と数えた")
	}
}

func TestCompareUsesSharedDraftsAndKeepsPairs(t *testing.T) {
	a := newTestApp(t)
	a.only = "revise"
	if err := a.full(); err != nil {
		t.Fatal(err)
	}
	revised := a.out
	a.out = filepath.Join(a.root, "tmp", "compare")
	a.drafts = []string{"d1"}
	before := calls(t)
	if err := a.compare(revised+":C", revised+":A"); err != nil {
		t.Fatal(err)
	}
	if got := calls(t) - before; got != 2*rounds {
		t.Errorf("判定の呼び出し = %d 回, want %d", got, 2*rounds)
	}
	// 同じ置き場に別の組を混ぜると、前の判定を使い回してしまう
	if err := a.compare(revised+":B", revised+":A"); err == nil {
		t.Error("別の組の判定が混ざるのに止めなかった")
	}
	if err := a.compare(revised+":AB", revised+":A"); err == nil {
		t.Error("対象の指定の誤りを見逃した")
	}
}

func TestPolishNeedsNoProofreaderResult(t *testing.T) {
	a := newTestApp(t)
	a.skill, a.drafts, a.only = "polish", []string{"d1"}, "revise"
	if err := a.pilot(); err != nil {
		t.Fatal(err)
	}
	a.skill = "proofread"
	if err := a.pilot(); err == nil {
		t.Error("別の skill の結果が同じ置き場に混ざるのに止めなかった")
	}
}
