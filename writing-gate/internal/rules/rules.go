// Package rules は writing-gate が当てるルールの定義と読み込みを持つ｡
// 文章の解析には関わらない｡
package rules

import (
	_ "embed"
	"encoding/json"
	"fmt"
	"regexp"
	"strings"
)

//go:embed rules.json
var embeddedRules []byte

// PhraseRule は語・句レベルの検出ルール｡置換先を持たないため prh には載せられない｡
type PhraseRule struct {
	ID       string   `json:"id"`
	Severity string   `json:"severity"`
	Message  string   `json:"message"`
	Guidance string   `json:"guidance"`
	Patterns []string `json:"patterns"`
	Regexps  []string `json:"regexps"`
	// Kinds は適用対象の行種別 ("heading", "body", "list", "table")｡
	// 空なら quote 以外の全行に当たる｡
	Kinds []string `json:"kinds,omitempty"`

	compiled []*regexp.Regexp
}

// AggregateRule は文書全体の集計ルールの設定｡
type AggregateRule struct {
	Enabled  bool   `json:"enabled"`
	Severity string `json:"severity"`

	// sentence_ending_repeat
	MinRun           int `json:"min_run"`
	SuffixRunes      int `json:"suffix_runes"`
	MinSentenceRunes int `json:"min_sentence_runes"`

	// style_mix
	MinSentences int `json:"min_sentences"`
	MaxExamples  int `json:"max_examples"`

	// metaphor_repeat
	MinCount int `json:"min_count"`
}

// Aggregates は集計ルールの束｡
type Aggregates struct {
	SentenceEndingRepeat AggregateRule `json:"sentence_ending_repeat"`
	StyleMix             AggregateRule `json:"style_mix"`
	MetaphorRepeat       AggregateRule `json:"metaphor_repeat"`
	BoldNotRendered      AggregateRule `json:"bold_not_rendered"`
}

// RuleSet は writing-gate が適用するルール一式｡
type RuleSet struct {
	Version         int           `json:"version"`
	PhraseRules     []*PhraseRule `json:"phrase_rules"`
	MetaphorMarkers []string      `json:"metaphor_markers"`
	Aggregates      Aggregates    `json:"aggregates"`
}

// LoadRules は埋め込みルールを読む｡
func LoadRules() (*RuleSet, error) {
	var rs RuleSet
	if err := json.Unmarshal(embeddedRules, &rs); err != nil {
		return nil, fmt.Errorf("埋め込みルールの解析に失敗しました: %w", err)
	}
	if err := rs.compile(); err != nil {
		return nil, err
	}
	return &rs, nil
}

// Matches は text に当たったパターンを、部分一致・正規表現の順で全て返す｡
// compile 済みの正規表現をパッケージの外へ出さないため、判定はここに閉じる｡
func (r *PhraseRule) Matches(text string) []string {
	var hits []string
	for _, pat := range r.Patterns {
		if pat != "" && strings.Contains(text, pat) {
			hits = append(hits, pat)
		}
	}
	for _, re := range r.compiled {
		if hit := re.FindString(text); hit != "" {
			hits = append(hits, hit)
		}
	}
	return hits
}

func (rs *RuleSet) compile() error {
	for _, r := range rs.PhraseRules {
		r.compiled = r.compiled[:0]
		for _, expr := range r.Regexps {
			re, err := regexp.Compile(expr)
			if err != nil {
				return fmt.Errorf("phrase_rule %s の正規表現が不正です (%s): %w", r.ID, expr, err)
			}
			r.compiled = append(r.compiled, re)
		}
	}
	return nil
}
