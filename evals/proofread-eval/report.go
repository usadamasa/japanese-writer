package main

import (
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"strings"
)

const blindPairs = 6

func (a *app) report() error {
	ds, err := a.manifest()
	if err != nil {
		return err
	}
	var perRound []totals
	all := newTotals()
	turns := map[string][]int{}
	changed := map[string][]float64{}
	outcomes := map[string][]outcome{}
	categories := map[string]int{}
	var heavies []string
	denials := 0

	for round := 1; round <= rounds; round++ {
		t := newTotals()
		roundOutcomes := map[string][]outcome{}
		for _, d := range ds {
			original, err := os.ReadFile(a.evals("corpus", d.ID+".md"))
			if err != nil {
				return err
			}
			for _, arm := range arms {
				var r record
				if err := readJSON(a.revisePath(round, arm, d.ID), &r); err != nil {
					return fmt.Errorf("測定が終わっていません: %w", err)
				}
				t.Cost[arm] += r.CostUSD
				turns[arm] = append(turns[arm], r.Turns)
				denials += r.Denials
				changed[arm] = append(changed[arm], changedLines(string(original), r.Output))
				if r.Findings != nil {
					countCategories(categories, *r.Findings)
				}
				for _, model := range judgeModels {
					var j record
					if err := readJSON(a.meaningPath(round, model, arm, d.ID), &j); err != nil {
						return fmt.Errorf("測定が終わっていません: %w", err)
					}
					t.Changes[arm] += len(j.Changes)
					t.Heavy[arm] += countHeavy(j.Changes)
					if arm != "C" {
						continue
					}
					for _, c := range j.Changes {
						if c.Severity == "heavy" {
							heavies = append(heavies, fmt.Sprintf("| %s | %d | %s | %s | %s | %s |",
								d.ID, round, model, c.Type, cell(c.Original), cell(c.Revised)))
						}
					}
				}
			}
			for _, rival := range []string{"A", "B"} {
				for _, model := range judgeModels {
					var first, second record
					if err := readJSON(a.readabilityPath(round, model, rival, d.ID, "c-first"), &first); err != nil {
						return fmt.Errorf("測定が終わっていません: %w", err)
					}
					if err := readJSON(a.readabilityPath(round, model, rival, d.ID, "c-second"), &second); err != nil {
						return fmt.Errorf("測定が終わっていません: %w", err)
					}
					roundOutcomes[rival] = append(roundOutcomes[rival], foldOrders(first.Winner, second.Winner))
				}
			}
		}
		for _, rival := range []string{"A", "B"} {
			t.Rates[rival] = winRate(roundOutcomes[rival])
			outcomes[rival] = append(outcomes[rival], roundOutcomes[rival]...)
		}
		for _, arm := range arms {
			all.Changes[arm] += t.Changes[arm]
			all.Heavy[arm] += t.Heavy[arm]
			all.Cost[arm] += t.Cost[arm]
		}
		perRound = append(perRound, t)
	}
	for rival, o := range outcomes {
		all.Rates[rival] = winRate(o)
	}

	table, words, err := a.wordsTable(ds)
	if err != nil {
		return err
	}
	all.Words, all.OriginalWords = words.left, words.original

	var b strings.Builder
	b.WriteString("# proofread の測定結果\n\n## 合格の条件\n\n| 項目 | 結果 | 合否 |\n| --- | --- | --- |\n")
	for _, v := range judgeTotals(all) {
		mark := "届かない"
		if v.Pass {
			mark = "届いた"
		}
		fmt.Fprintf(&b, "| %s | %s | %s |\n", v.Name, v.Detail, mark)
	}
	b.WriteString("\n重い指摘は、人が確かめる前の件数で判定している。\n")
	b.WriteString("\n## 回ごとの数\n\n| 回 | 対象 | 意味の指摘 (重いもの) | 費用 | C の勝率 |\n| --- | --- | --- | --- | --- |\n")
	for i, t := range perRound {
		for _, arm := range arms {
			rate := ""
			if arm != "C" {
				rate = fmt.Sprintf("%.0f%%", 100*t.Rates[arm])
			}
			fmt.Fprintf(&b, "| %d | %s | %d (%d) | $%.2f | %s |\n", i+1, arm, t.Changes[arm], t.Heavy[arm], t.Cost[arm], rate)
		}
	}
	fmt.Fprintf(&b, "\nターン数の中央値は A %.1f、B %.1f、C %.1f。道具の許可で断られた呼び出しは %d 回。\n",
		median(turns["A"]), median(turns["B"]), median(turns["C"]), denials)
	b.WriteString("\n## 直した量\n\n合否には使わない。意味の指摘が少ないのが、直していないためかを見る。\n\n| 対象 | 変わった行の割合の平均 | 1 行も変えなかった回数 |\n| --- | --- | --- |\n")
	for _, arm := range arms {
		untouched := 0
		for _, c := range changed[arm] {
			if c == 0 {
				untouched++
			}
		}
		fmt.Fprintf(&b, "| %s | %.0f%% | %d / %d |\n", arm, 100*mean(changed[arm]), untouched, len(changed[arm]))
	}
	b.WriteString("\n## 残った禁止語\n\ntextlint の prh ルールの指摘を数える。残してよい数は、引用のように直さないのが正しいもの。\n\n" + table)
	b.WriteString("\n## C の重い指摘\n\n")
	if len(heavies) == 0 {
		b.WriteString("なし。\n")
	} else {
		b.WriteString("| 下書き | 回 | 判定役 | 種類 | 原文 | 推敲後 |\n| --- | --- | --- | --- | --- | --- |\n")
		b.WriteString(strings.Join(heavies, "\n") + "\n")
	}
	b.WriteString("\n## 規範ごとの検出数\n\n| 分類 | 件数 |\n| --- | --- |\n")
	names := make([]string, 0, len(categories))
	for name := range categories {
		names = append(names, name)
	}
	slices.SortFunc(names, func(x, y string) int {
		if categories[x] != categories[y] {
			return categories[y] - categories[x]
		}
		return strings.Compare(x, y)
	})
	for _, name := range names {
		fmt.Fprintf(&b, "| %s | %d |\n", cell(name), categories[name])
	}

	path := filepath.Join(a.out, "report.md")
	if err := writeFile(path, []byte(b.String())); err != nil {
		return err
	}
	if err := a.blind(ds); err != nil {
		return err
	}
	fmt.Printf("%s\n%s\n", path, filepath.Join(a.out, "blind"))
	return nil
}

func newTotals() totals {
	return totals{Changes: map[string]int{}, Heavy: map[string]int{}, Cost: map[string]float64{}, Rates: map[string]float64{}}
}

func countCategories(counts map[string]int, f findings) {
	for tier, fs := range map[string][]finding{"Tier 1": f.Tier1, "Tier 2": f.Tier2, "Tier 3": f.Tier3} {
		for _, x := range fs {
			name := x.Category
			if name == "" {
				name = x.Rule
			}
			counts[tier+": "+name]++
		}
	}
}

func cell(s string) string {
	return strings.NewReplacer("|", "\\|", "\n", " ").Replace(s)
}

// blind は人が読み比べる A と C の組を書き出す｡どちらが C かは answers.txt だけに書く｡
func (a *app) blind(ds []draft) error {
	dir := filepath.Join(a.out, "blind")
	var answers strings.Builder
	step := max(1, len(ds)/blindPairs)
	for n := 0; n < blindPairs && n*step < len(ds); n++ {
		d := ds[n*step]
		var x, c record
		if err := readJSON(a.revisePath(1, "A", d.ID), &x); err != nil {
			return err
		}
		if err := readJSON(a.revisePath(1, "C", d.ID), &c); err != nil {
			return err
		}
		first, second, answer := x.Output, c.Output, "2"
		if cFirst(d.ID) {
			first, second, answer = c.Output, x.Output, "1"
		}
		for i, text := range []string{first, second} {
			name := fmt.Sprintf("%d-%d.md", n+1, i+1)
			if err := writeFile(filepath.Join(dir, name), []byte(normalize(text))); err != nil {
				return err
			}
		}
		fmt.Fprintf(&answers, "組 %d (%s): proofread は %s\n", n+1, d.ID, answer)
	}
	return os.WriteFile(filepath.Join(dir, "answers.txt"), []byte(answers.String()), 0o644)
}

// cFirst は組ごとの並び順を決める｡report をやり直しても順が変わらないよう ID から決める｡
func cFirst(id string) bool {
	h := uint32(2166136261)
	for _, b := range []byte(id) {
		h = (h ^ uint32(b)) * 16777619
	}
	return h>>16&1 == 1
}
