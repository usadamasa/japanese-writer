package main

import (
	"errors"
	"fmt"
	"io/fs"
	"path/filepath"
	"strings"
)

// side は比べる片方｡"結果の置き場:A" のように、どの置き場のどの出力かを指す｡
type side struct {
	out string
	arm string
}

func parseSide(s string) (side, error) {
	i := strings.LastIndex(s, ":")
	if i <= 0 || !strings.Contains("ABC", s[i+1:]) || len(s[i+1:]) != 1 {
		return side{}, fmt.Errorf("比べる相手は「結果の置き場:A」の形で指定してください: %s", s)
	}
	out, err := filepath.Abs(s[:i])
	return side{out: out, arm: s[i+1:]}, err
}

// compare は、推敲の済んだ 2 つの出力を 1 対 1 で判定させる｡A と B や、別の置き場にある 2 つの版の C を比べる｡
// 両方にそろっている下書きと回だけを使い、判定は --out に残す｡
func (a *app) compare(leftArg, rightArg string) error {
	left, err := parseSide(leftArg)
	if err != nil {
		return err
	}
	right, err := parseSide(rightArg)
	if err != nil {
		return err
	}
	ds, err := a.manifest()
	if err != nil {
		return err
	}
	if len(a.drafts) > 0 {
		if ds, err = a.sample(ds); err != nil {
			return err
		}
	}
	type pair struct{ id, first, second string }
	var pairs []pair
	var jobs []job
	model := judgeModels[0]
	for round := 1; round <= rounds; round++ {
		for _, d := range ds {
			var l, r record
			errL := readJSON((&app{out: left.out}).revisePath(round, left.arm, d.ID), &l)
			errR := readJSON((&app{out: right.out}).revisePath(round, right.arm, d.ID), &r)
			if errors.Is(errL, fs.ErrNotExist) || errors.Is(errR, fs.ErrNotExist) {
				continue
			}
			if err := errors.Join(errL, errR); err != nil {
				return err
			}
			p := pair{
				id:     fmt.Sprintf("%s %d 回目", d.ID, round),
				first:  a.readabilityPath(round, model, "right", d.ID, "left-first"),
				second: a.readabilityPath(round, model, "right", d.ID, "left-second"),
			}
			pairs = append(pairs, p)
			jobs = append(jobs,
				job{p.first, func() (record, reply, error) { return a.judgeReadability(model, l.Output, r.Output) }},
				job{p.second, func() (record, reply, error) { return a.judgeReadability(model, r.Output, l.Output) }})
		}
	}
	if len(pairs) == 0 {
		return errors.New("両方に推敲の結果がある下書きがありません")
	}
	label := fmt.Sprintf("%s:%s\n%s:%s\n", left.out, left.arm, right.out, right.arm)
	if err := pinText(filepath.Join(a.out, "compare.txt"), label); err != nil {
		return err
	}
	if err := a.runJobs(jobs); err != nil {
		return err
	}
	var outcomes []outcome
	for _, p := range pairs {
		var first, second record
		if err := errors.Join(readJSON(p.first, &first), readJSON(p.second, &second)); err != nil {
			return err
		}
		o := foldOrders(first.Winner, second.Winner)
		outcomes = append(outcomes, o)
		fmt.Printf("%s: %s\n", p.id, map[outcome]string{winC: "左の勝ち", winX: "右の勝ち", tie: "引き分け"}[o])
	}
	fmt.Printf("左 (%s) の勝率は %.0f%% (%d 組)\n", leftArg, 100*winRate(outcomes), len(outcomes))
	return nil
}
