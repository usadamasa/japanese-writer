package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"
)

// lintWords は text に残っている禁止語 (textlint の prh ルールの指摘) を数える｡モデルは呼ばない｡
func (a *app) lintWords(text string) (int, error) {
	dir, err := os.MkdirTemp("", "proofread-eval-words-")
	if err != nil {
		return 0, err
	}
	defer func() { _ = os.RemoveAll(dir) }()
	file, out := filepath.Join(dir, "draft.md"), filepath.Join(dir, "result.json")
	if err := os.WriteFile(file, []byte(text), 0o644); err != nil {
		return 0, err
	}
	cmd := exec.Command(filepath.Join(a.root, "scripts", "textlint-run.sh"),
		"--config", filepath.Join(a.root, "skills", "textlint-check", "configs", "base.textlintrc.json"),
		"--output", out, file)
	if b, err := cmd.CombinedOutput(); err != nil {
		return 0, fmt.Errorf("textlint-run.sh: %w: %s", err, strings.TrimSpace(string(b)))
	}
	b, err := os.ReadFile(out)
	if err != nil {
		return 0, err
	}
	return countWords(b)
}

func countWords(result []byte) (int, error) {
	var r struct {
		Remaining *[]struct {
			Rule string `json:"ruleId"`
		} `json:"remaining_issues"`
	}
	if err := json.Unmarshal(result, &r); err != nil || r.Remaining == nil {
		return 0, errors.Join(errors.New("textlint の結果を読めません"), err)
	}
	n := 0
	for _, issue := range *r.Remaining {
		if issue.Rule == "prh" || strings.HasSuffix(issue.Rule, "/prh") {
			n++
		}
	}
	return n, nil
}

// wordsLeft は、残してよい数を引いた、直すべき禁止語の合計｡
type wordsLeft struct {
	original int // 測る回数だけ足す
	left     map[string]int
}

// wordsTable は、推敲の済んだ下書きごとに、禁止語が原文と A・B・C にいくつ残ったかを並べ、直すべきものを合計する｡
func (a *app) wordsTable(ds []draft) (string, wordsLeft, error) {
	sum := wordsLeft{left: map[string]int{}}
	type cellKey struct{ row, col int }
	texts := map[cellKey]string{}
	var rows []draft
	for _, d := range ds {
		found := false
		for round := 1; round <= rounds; round++ {
			for i, arm := range arms {
				var r record
				err := readJSON(a.revisePath(round, arm, d.ID), &r)
				if errors.Is(err, fs.ErrNotExist) {
					continue
				}
				if err != nil {
					return "", sum, err
				}
				texts[cellKey{len(rows), 1 + i*rounds + round - 1}] = r.Output
				found = true
			}
		}
		if !found {
			continue
		}
		original, err := os.ReadFile(a.evals("corpus", d.ID+".md"))
		if err != nil {
			return "", sum, err
		}
		texts[cellKey{len(rows), 0}] = string(original)
		rows = append(rows, d)
	}

	counts := map[cellKey]int{}
	var mu sync.Mutex
	var wg sync.WaitGroup
	var errs []error
	sem := make(chan struct{}, a.parallel)
	for key, text := range texts {
		sem <- struct{}{}
		wg.Go(func() {
			defer func() { <-sem }()
			n, err := a.countWords(text)
			mu.Lock()
			defer mu.Unlock()
			counts[key] = n
			if err != nil {
				errs = append(errs, err)
			}
		})
	}
	wg.Wait()
	if err := errors.Join(errs...); err != nil {
		return "", sum, err
	}

	var b strings.Builder
	b.WriteString("| 下書き | 残してよい数 | 原文 |")
	for _, arm := range arms {
		for round := 1; round <= rounds; round++ {
			fmt.Fprintf(&b, " %s %d 回目 |", arm, round)
		}
	}
	b.WriteString("\n| --- | --- | --- |" + strings.Repeat(" --- |", len(arms)*rounds) + "\n")
	for row, d := range rows {
		fmt.Fprintf(&b, "| %s | %d |", d.ID, d.KeepWords)
		for col := range 1 + len(arms)*rounds {
			if _, ok := texts[cellKey{row, col}]; ok {
				fmt.Fprintf(&b, " %d |", counts[cellKey{row, col}])
				// 下書きごとに 0 で止め、引用まで消した分でほかの下書きの直し残しを打ち消さない
				left := max(0, counts[cellKey{row, col}]-d.KeepWords)
				if col == 0 {
					sum.original += left * rounds
				} else {
					sum.left[arms[(col-1)/rounds]] += left
				}
			} else {
				b.WriteString(" - |")
			}
		}
		b.WriteString("\n")
	}
	return b.String(), sum, nil
}

func (a *app) words() error {
	ds, err := a.manifest()
	if err != nil {
		return err
	}
	table, _, err := a.wordsTable(ds)
	if err != nil {
		return err
	}
	fmt.Print(table)
	return nil
}
