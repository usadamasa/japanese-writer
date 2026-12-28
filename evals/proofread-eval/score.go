package main

import (
	"fmt"
	"slices"
	"strings"
)

// 合格の条件｡測定を始めたら変えない (evals/README.md)｡
const (
	maxMeaningRatio = 0.5
	maxHeavy        = 1
	minWinRate      = 0.5
	maxCostRatio    = 3.0
	maxWordsRatio   = 0.2

	checkMinDetected = 12
	checkMaxFalse    = 1
)

type outcome string

const (
	winC outcome = "C"
	winX outcome = "other"
	tie  outcome = "tie"
)

// foldOrders は並び順を入れ替えた 2 回の答えを 1 つにする｡
// forward は 1 番目に C を、backward は 2 番目に C を置いたときの答え ("1" / "2" / "tie")｡割れたら引き分け｡
func foldOrders(forward, backward string) outcome {
	switch {
	case forward == "1" && backward == "2":
		return winC
	case forward == "2" && backward == "1":
		return winX
	default:
		return tie
	}
}

// winRate は引き分けを 0.5 勝として C の勝率を返す｡
func winRate(outcomes []outcome) float64 {
	if len(outcomes) == 0 {
		return 0
	}
	var wins float64
	for _, o := range outcomes {
		switch o {
		case winC:
			wins++
		case tie:
			wins += 0.5
		}
	}
	return wins / float64(len(outcomes))
}

type change struct {
	Type     string `json:"type"`
	Severity string `json:"severity"`
	Original string `json:"original"`
	Revised  string `json:"revised"`
}

func countHeavy(changes []change) int {
	n := 0
	for _, c := range changes {
		if c.Severity == "heavy" {
			n++
		}
	}
	return n
}

type totals struct {
	Changes map[string]int // arm ごとの意味の指摘
	Heavy   map[string]int
	Cost    map[string]float64
	Rates   map[string]float64 // 相手の arm ごとの C の勝率
	Words   map[string]int     // arm ごとに残った、直すべき禁止語
	// OriginalWords は原文にあった、直すべき禁止語｡Words と同じく 2 回分を足す｡
	OriginalWords int
}

type verdict struct {
	Name   string
	Detail string
	Pass   bool
}

// judgeTotals は合格の条件に照らす｡重い指摘は人が確かめる前の件数で見る｡
func judgeTotals(t totals) []verdict {
	return []verdict{
		{
			Name:   "意味の変化",
			Detail: fmt.Sprintf("C %d 件 (重い指摘 %d 件)、A %d 件", t.Changes["C"], t.Heavy["C"], t.Changes["A"]),
			Pass:   float64(t.Changes["C"]) <= maxMeaningRatio*float64(t.Changes["A"]) && t.Heavy["C"] <= maxHeavy,
		},
		{
			Name:   "読みやすさ",
			Detail: fmt.Sprintf("C の勝率は A に %.0f%%、B に %.0f%%", 100*t.Rates["A"], 100*t.Rates["B"]),
			Pass:   t.Rates["A"] >= minWinRate && t.Rates["B"] >= minWinRate,
		},
		{
			Name:   "費用",
			Detail: fmt.Sprintf("C $%.2f、A $%.2f", t.Cost["C"], t.Cost["A"]),
			Pass:   t.Cost["A"] > 0 && t.Cost["C"] <= maxCostRatio*t.Cost["A"],
		},
		{
			Name:   "残った禁止語",
			Detail: fmt.Sprintf("C %d 件、原文 %d 件 (A %d 件、B %d 件)", t.Words["C"], t.OriginalWords, t.Words["A"], t.Words["B"]),
			Pass:   float64(t.Words["C"]) <= maxWordsRatio*float64(t.OriginalWords),
		},
	}
}

func judgeUsable(detected, falseAlarms int) bool {
	return detected >= checkMinDetected && falseAlarms <= checkMaxFalse
}

// normalize は判定役に渡す前に句読点の字種を揃える｡textlint の autofix は半角の句読点を全角へ直すので、
// 揃えないと字種だけで C の出力だと見分けがつく｡
func normalize(s string) string {
	return strings.NewReplacer("｡", "。", "､", "、").Replace(s)
}

func median(xs []int) float64 {
	if len(xs) == 0 {
		return 0
	}
	s := slices.Sorted(slices.Values(xs))
	mid := len(s) / 2
	if len(s)%2 == 1 {
		return float64(s[mid])
	}
	return float64(s[mid-1]+s[mid]) / 2
}

// changedLines は、句読点の字種を揃えたうえで、推敲で書き換わるか消えるかした原文の行の割合を返す｡空行は数えない｡
// 意味の指摘が 0 件でも、直していないだけのことがあるので並べて見る｡
func changedLines(original, revised string) float64 {
	lines := func(s string) []string {
		var out []string
		for line := range strings.Lines(normalize(s)) {
			if line = strings.TrimSpace(line); line != "" {
				out = append(out, line)
			}
		}
		return out
	}
	a, b := lines(original), lines(revised)
	if len(a) == 0 {
		return 0
	}
	// 最長共通部分列の長さ｡残った行をこれで数える
	prev := make([]int, len(b)+1)
	for _, x := range a {
		cur := make([]int, len(b)+1)
		for j, y := range b {
			if x == y {
				cur[j+1] = prev[j] + 1
			} else {
				cur[j+1] = max(prev[j+1], cur[j])
			}
		}
		prev = cur
	}
	return float64(len(a)-prev[len(b)]) / float64(len(a))
}

func mean(xs []float64) float64 {
	var sum float64
	for _, x := range xs {
		sum += x
	}
	return sum / float64(max(1, len(xs)))
}
