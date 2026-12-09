package rules

import (
	"slices"
	"testing"
)

// findRule は id でルールを引く｡
func findRule(rs *RuleSet, id string) *PhraseRule {
	for _, r := range rs.PhraseRules {
		if r.ID == id {
			return r
		}
	}
	return nil
}

func TestLoadRulesEmbedded(t *testing.T) {
	rs, err := LoadRules()
	if err != nil {
		t.Fatalf("LoadRules: %v", err)
	}

	ids := make([]string, 0, len(rs.PhraseRules))
	for _, r := range rs.PhraseRules {
		ids = append(ids, r.ID)
		if r.Severity == "" {
			t.Errorf("%s: severity が空", r.ID)
		}
		if r.Message == "" {
			t.Errorf("%s: message が空", r.ID)
		}
		if len(r.compiled) != len(r.Regexps) {
			t.Errorf("%s: 正規表現が compile されていない", r.ID)
		}
	}
	for _, want := range []string{"process-leak", "pink-elephant"} {
		if !slices.Contains(ids, want) {
			t.Errorf("phrase_rule %s が無い (ids=%v)", want, ids)
		}
	}
	if !rs.Aggregates.SentenceEndingRepeat.Enabled {
		t.Error("sentence_ending_repeat が無効になっている")
	}
	if b := rs.Aggregates.BoldNotRendered; !b.Enabled || b.Severity == "" {
		t.Errorf("bold_not_rendered の設定が不足している: %+v", b)
	}
}

func TestPhraseRuleMatches(t *testing.T) {
	rs, err := LoadRules()
	if err != nil {
		t.Fatalf("LoadRules: %v", err)
	}

	tests := []struct {
		name string
		id   string
		text string
		want bool
	}{
		{"部分一致で拾う", "process-leak", "ご指示のとおり、設定を分割した｡", true},
		{"正規表現で拾う", "pink-elephant", "以前は symlink だったが、今は不要になった｡", true},
		{"レビューでの前提変更を拾う", "process-leak", "レビューでこの前提を外し、本文を書き直した｡", true},
		{"初版の前提を拾う", "pink-elephant", "初版はこの前提で書いていた｡", true},
		{"当たらない文は空", "process-leak", "設定の原本は config/settings/ に置く｡", false},
		{"句点の後に主題句だけ残す行を拾う", "wrap-orphan-topic", "案を並べてレビューを通してから送る｡agy は", true},
		{"句点で切った行は拾わない", "wrap-orphan-topic", "案を並べてレビューを通してから送る｡", false},
		{"inline code の除去跡は拾わない", "wrap-orphan-topic", "有効化はユーザーが手で行う｡ が", false},
		{"括弧内に読点で 4 つ以上並べた列挙を拾う", "inline-enumeration", "install 後の前提確認 (herdr か rex､go/jq､statusline の state file､バイナリ､peer messaging)｡", true},
		{"全角読点の列挙も拾う", "inline-enumeration", "前提を確かめる (git、jq、go、task)。", true},
		{"括弧内の 3 項目は拾わない", "inline-enumeration", "対象は 3 種類 (wiki、ADR、blog) ある｡", false},
		{"識別子を中黒で 3 つ以上並べた列挙を拾う", "member-name-list", "前提: go・go-arch-lint・golangci-lint・gosec が PATH にある｡", true},
		{"先頭が inline code の中黒の列挙を拾う", "member-name-list", "・vulncheck・arch-baseline は含めない｡", true},
		{"inline code を中黒で並べた除去跡を拾う", "member-name-list", "・・・ の 4 本は flake が配る｡", true},
		{"識別子 2 つの中黒は拾わない", "member-name-list", "go・jq が要る｡", false},
		{"和語の中黒は拾わない", "member-name-list", "読み・書き・計算を扱う｡", false},
		{"和語から始まる中黒の並びは拾わない", "member-name-list", "wiki ページ・ADR・Design Doc を扱う｡", false},
		{"パスを「と」で 3 つ以上つないだ列挙を拾う", "member-name-list", "~/go と ~/.npm と ~/.codex を作らないよう渡す｡", true},
		{"識別子 2 つを「と」でつないだ並びは拾わない", "member-name-list", "go と jq が要る｡", false},
		{"和語を「と」でつないだ並びは拾わない", "member-name-list", "読みと書きと計算を扱う｡", false},
		{"未議論であることの注記を拾う", "in-progress-note", "この位置づけは責任者とは議論していない｡", true},
		{"現時点ではの否定述語を拾う", "in-progress-note", "対象リポジトリには自動更新ツールを現時点では導入していない｡", true},
		{"日付時点でのの否定述語を拾う", "in-progress-note", "2026-11-04 時点で対象リポジトリには自動更新ツールを導入しておらず、更新は手動の Pull Request で行う｡", true},
		{"している途中での注記を拾う", "in-progress-note", "更新 Pull Request を自動で出す仕組みは整備している途中で、手動運用が続いている｡", true},
		{"現時点ではだけで否定述語が無ければ拾わない", "in-progress-note", "現時点ではこの設計が正しい｡", false},
		{"移行元の無い移行中の注記を拾う", "in-progress-note", "設定は移行中で、新しい形式の項目と古い形式の項目が混ざる｡", true},
		{"まだ入っていないものがあるという注記を拾う", "in-progress-note", "まだ入っていない plugin がある｡", true},
		{"移行中の挙動の説明は拾わない", "in-progress-note", "移行中でも読み込みは止まらない｡", false},
		{"まだの否定に条件が続く文は拾わない", "in-progress-note", "まだ使っていない変数があると lint が落ちる｡", false},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			rule := findRule(rs, tt.id)
			if rule == nil {
				t.Fatalf("ルール %s が無い", tt.id)
			}
			got := rule.Matches(tt.text)
			if (len(got) > 0) != tt.want {
				t.Errorf("Matches(%q) = %v, want hit=%v", tt.text, got, tt.want)
			}
		})
	}
}

func TestCompileRejectsBadRegexp(t *testing.T) {
	rs := RuleSet{PhraseRules: []*PhraseRule{{ID: "x", Regexps: []string{"("}}}}
	if err := rs.compile(); err == nil {
		t.Error("不正な正規表現でエラーを返していない")
	}
}
