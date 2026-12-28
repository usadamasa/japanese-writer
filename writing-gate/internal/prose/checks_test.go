package prose

import (
	"strings"
	"testing"

	"github.com/usadamasa/japanese-writer/writing-gate/internal/rules"
)

// loadTestRules は埋め込みルールだけを読み込む｡
func loadTestRules(t *testing.T) *rules.RuleSet {
	t.Helper()
	rs, err := rules.LoadRules()
	if err != nil {
		t.Fatalf("LoadRules: %v", err)
	}
	return rs
}

// findingIDs は検出結果のルール ID を出現順に返す｡
func findingIDs(findings []Finding) []string {
	ids := make([]string, 0, len(findings))
	for _, f := range findings {
		ids = append(ids, f.RuleID)
	}
	return ids
}

func hasRule(findings []Finding, ruleID string) bool {
	for _, f := range findings {
		if f.RuleID == ruleID {
			return true
		}
	}
	return false
}

func TestCheckPhrases(t *testing.T) {
	rs := loadTestRules(t)

	tests := []struct {
		name   string
		src    string
		wantID string
		want   bool
	}{
		{
			name:   "制作過程の痕跡を拾う",
			src:    "ご指示のとおり、設定を分割した｡\n",
			wantID: "process-leak",
			want:   true,
		},
		{
			name:   "節の追加理由の説明を拾う",
			src:    "この節は読み手の理解を助けるために追加した｡\n",
			wantID: "process-leak",
			want:   true,
		},
		{
			name:   "方針転換の経緯注記を拾う",
			src:    "以前は symlink だったが、現在は不要になった｡\n",
			wantID: "pink-elephant",
			want:   true,
		},
		{
			name:   "却下案の供養を拾う",
			src:    "この手順では Homebrew は採用していません｡\n",
			wantID: "pink-elephant",
			want:   true,
		},
		{
			name:   "作業の進行状況の注記を拾う",
			src:    "設定ファイルを置く (張る側を Makefile から deploy.sh へ移行中)｡\n",
			wantID: "in-progress-note",
			want:   true,
		},
		{
			name:   "移行の手順の中の移行中は拾わない",
			src:    "移行中にエラーが出たら、ログを確認する｡\n",
			wantID: "in-progress-note",
			want:   false,
		},
		{
			name:   "書き手が確かめていないことの申告を拾う",
			src:    "作成者は仕様書を読んでおらず、記載との照合は済んでいない｡\n",
			wantID: "author-verification-note",
			want:   true,
		},
		{
			name:   "確かめていない事柄を主語にした文は拾わない",
			src:    "仕様書の記載との照合は確かめていない｡\n",
			wantID: "author-verification-note",
			want:   false,
		},
		{
			name:   "件数を予告するだけの前置きの行を拾う",
			src:    "懸念は次の 3 点｡\n\n- 費用\n- 期間\n- 体制\n",
			wantID: "count-preface-line",
			want:   true,
		},
		{
			name:   "コロンで受ける箇条書きの導入は拾わない",
			src:    "懸念は次の 3 点:\n\n- 費用\n- 期間\n- 体制\n",
			wantID: "count-preface-line",
			want:   false,
		},
		{
			name:   "件数の後に内容が続く文は拾わない",
			src:    "出せる指示は次の 3 つ｡親から促さず、出てきたときだけ受ける｡\n",
			wantID: "count-preface-line",
			want:   false,
		},
		{
			name:   "コードブロック内は対象外",
			src:    "説明の文｡\n\n```\nご指示のとおり\n```\n",
			wantID: "process-leak",
			want:   false,
		},
		{
			name:   "インラインコード内は対象外",
			src:    "`ご指示のとおり` という文字列を検出する｡\n",
			wantID: "process-leak",
			want:   false,
		},
		{
			name:   "引用行は対象外",
			src:    "> ご指示のとおり対応しました\n",
			wantID: "process-leak",
			want:   false,
		},
		{
			name:   "無関係な文は拾わない",
			src:    "設定の原本は config/settings/ に置く｡\n",
			wantID: "process-leak",
			want:   false,
		},
		{
			name:   "動詞終止形の見出しを拾う",
			src:    "## 使う\n",
			wantID: "heading-verb-form",
			want:   true,
		},
		{
			name:   "名詞形の見出しは拾わない",
			src:    "## 使い方\n",
			wantID: "heading-verb-form",
			want:   false,
		},
		{
			name:   "見出し以外の同じ語尾は拾わない",
			src:    "- 使う\n",
			wantID: "heading-verb-form",
			want:   false,
		},
		{
			name:   "手順を説明する長い見出しは拾わない",
			src:    "## Step 1: スクリプトを実行する\n",
			wantID: "heading-verb-form",
			want:   false,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := Check(ParseDocument("t.md", tt.src), rs)
			if hasRule(got, tt.wantID) != tt.want {
				t.Errorf("hasRule(%s) = %v, want %v (findings=%v)",
					tt.wantID, !tt.want, tt.want, findingIDs(got))
			}
		})
	}
}

func TestDisableMarker(t *testing.T) {
	rs := loadTestRules(t)

	t.Run("全ルールを無効化する", func(t *testing.T) {
		src := "<!-- writing-gate-disable -->\n\nご指示のとおり対応した｡\n"
		if got := Check(ParseDocument("t.md", src), rs); len(got) != 0 {
			t.Errorf("検出 0 件のはずが %v", findingIDs(got))
		}
	})

	t.Run("ルールを指定して無効化する", func(t *testing.T) {
		src := "<!-- writing-gate-disable pink-elephant -->\n\n" +
			"以前は symlink だったが、現在は不要になった｡\nご指示のとおり対応した｡\n"
		got := Check(ParseDocument("t.md", src), rs)
		if hasRule(got, "pink-elephant") {
			t.Errorf("pink-elephant は無効化されているはず: %v", findingIDs(got))
		}
		if !hasRule(got, "process-leak") {
			t.Errorf("process-leak は生きているはず: %v", findingIDs(got))
		}
	})
}

func TestCheckSentenceEndingRepeat(t *testing.T) {
	rs := loadTestRules(t)

	tests := []struct {
		name string
		src  string
		want bool
	}{
		{
			name: "同じ語尾が 3 文続いたら拾う",
			src: "設定は原本から生成している｡\n" +
				"生成物はコミットしている｡\n" +
				"検証は pre-commit で実施している｡\n",
			want: true,
		},
		{
			name: "2 文なら拾わない",
			src: "設定は原本から生成している｡\n" +
				"生成物はコミットしている｡\n",
			want: false,
		},
		{
			name: "段落が変われば連続とみなさない",
			src: "設定は原本から生成している｡\n生成物はコミットしている｡\n\n" +
				"検証は pre-commit で実施している｡\n",
			want: false,
		},
		{
			name: "箇条書きの並列は拾わない",
			src: "- 設定は原本から生成している\n" +
				"- 生成物はコミットしている\n" +
				"- 検証は pre-commit で実施している\n",
			want: false,
		},
		{
			name: "ひらがなで終わらない行の並びは拾わない",
			src: "えらい(大変) / おそがい(恐ろしい) /\n" +
				"いごく(動く) / ちゃっと(すぐ) /\n" +
				"やぐい(出来が悪い) / こすい(ずるい) /\n",
			want: false,
		},
		{
			name: "英文が続いても拾わない",
			src: "This is the first line of the note\n" +
				"That was the second line of the note\n" +
				"Here comes the third line of the note\n",
			want: false,
		},
		{
			name: "語尾が違えば拾わない",
			src: "設定は原本から生成する｡\n" +
				"生成物はコミットした｡\n" +
				"検証は pre-commit が担う｡\n",
			want: false,
		},
		{
			name: "折り返した文が混ざっても、同じ語尾が 3 文続いたら拾う",
			src: "設定は config/ にある原本から\n生成している｡\n" +
				"生成物はコミットしている｡\n" +
				"検証は pre-commit で実施している｡\n",
			want: true,
		},
		{
			name: "句点の無い一文改行でも、同じ語尾が 3 文続いたら拾う",
			src: "設定は原本から生成している\n" +
				"生成物はコミットしている\n" +
				"検証は pre-commit で実施している\n",
			want: true,
		},
		{
			name: "折り返した 1 文の行末が揃っていても拾わない",
			src:  "原本から生成している\n設定と、手元で管理している\n鍵と、別に保存している\nログを消す｡\n",
			want: false,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := Check(ParseDocument("t.md", tt.src), rs)
			if hasRule(got, "sentence-ending-repeat") != tt.want {
				t.Errorf("sentence-ending-repeat = %v, want %v (findings=%v)",
					!tt.want, tt.want, findingIDs(got))
			}
		})
	}
}

func TestClassifyStyle(t *testing.T) {
	tests := []struct {
		text string
		want string
	}{
		{"設定を生成する", "plain"},
		{"設定を生成した", "plain"},
		{"設定は要らない", "plain"},
		{"設定を生成します", "desumasu"},
		{"設定を生成しました", "desumasu"},
		{"これは設定です", "desumasu"},
		{"確認だけで済ます", "plain"}, // 本動詞の「ます」は丁寧語ではない
		{"部下を励ます", "plain"},   // 同上
		{"湯を冷ます", "plain"},    // 同上
		{"人を だます", "plain"},   // ひらがなでも連用形でなければ本動詞
		{"設定を書き換えます", "desumasu"},
		// 一段動詞は連用形に送り仮名が無く、漢字の直後に「ます」が付く｡
		{"オプションの一覧は --help に出ます", "desumasu"},
		{"ここに結果を見ます", "desumasu"},
		{"あとで通知が来ます", "desumasu"},
		{"生成物は build 配下", ""}, // 体言止めは判定しない
		// 依頼・命令の形は「い」で終わるが形容詞ではなく、どちらの文体でも書かれる｡
		{"表示されたら押してください", ""},
		{"ターミナルで Enter を押してください", ""},
		{"~/bin に PATH を通してください", ""},
		{"そのときは --force を付けてください", ""},
		{"ここに名前を書いて下さい", ""},
		{"手を洗いなさい", ""},
		{"こちらが設定でございます", "desumasu"},
		// 文末が引用なら、文体は引用元のもの｡
		{"対象の文: 「設定を生成します」", ""},
		{"対象の文: 「設定を生成します", ""}, // 引用の中の句点で割られた前半
		{"「設定を生成します」と書く", "plain"},
	}
	for _, tt := range tests {
		t.Run(tt.text, func(t *testing.T) {
			if got := classifyStyle(tt.text); got != tt.want {
				t.Errorf("classifyStyle(%q) = %q, want %q", tt.text, got, tt.want)
			}
		})
	}
}

func TestCheckStyleMix(t *testing.T) {
	rs := loadTestRules(t)

	t.Run("少数派を指摘する", func(t *testing.T) {
		src := "設定を生成する｡\n原本を編集した｡\n検証は pre-commit が担う｡\n" +
			"生成物はコミットした｡\nこの節は補足です｡\n"
		got := Check(ParseDocument("t.md", src), rs)
		if !hasRule(got, "style-mix") {
			t.Fatalf("style-mix を検出するはず: %v", findingIDs(got))
		}
		for _, f := range got {
			if f.RuleID == "style-mix" && !strings.Contains(f.Excerpt, "補足") {
				t.Errorf("少数派の文を指すはず: %q", f.Excerpt)
			}
		}
	})

	t.Run("統一されていれば拾わない", func(t *testing.T) {
		src := "設定を生成する｡\n原本を編集した｡\n検証は pre-commit が担う｡\n" +
			"生成物はコミットした｡\nこの節は補足である｡\n"
		if got := Check(ParseDocument("t.md", src), rs); hasRule(got, "style-mix") {
			t.Errorf("style-mix は出ないはず: %v", findingIDs(got))
		}
	})

	t.Run("ですます体の文書の依頼文を混在に数えない", func(t *testing.T) {
		src := "設定は原本から生成します｡\n生成物はコミットします｡\n検証は pre-commit が担います｡\n" +
			"原本は config/ に置きます｡\n手順は次のとおりです｡\n\n" +
			"表示されたら押してください｡\nターミナルで Enter を押してください｡\n" +
			"~/bin に PATH を通してください｡\nそのときは --force を付けてください｡\n"
		if got := Check(ParseDocument("t.md", src), rs); hasRule(got, "style-mix") {
			t.Errorf("style-mix は出ないはず: %v", findingIDs(got))
		}
	})

	t.Run("である体の文書の依頼文を混在に数えない", func(t *testing.T) {
		src := "設定を生成する｡\n原本を編集した｡\n検証は pre-commit が担う｡\n" +
			"生成物はコミットした｡\n原本は config/ に置く｡\n表示されたら押してください｡\n"
		if got := Check(ParseDocument("t.md", src), rs); hasRule(got, "style-mix") {
			t.Errorf("style-mix は出ないはず: %v", findingIDs(got))
		}
	})

	t.Run("かぎ括弧で引用した文を混在に数えない", func(t *testing.T) {
		src := "設定を生成する｡\n原本を編集した｡\n検証は pre-commit が担う｡\n" +
			"生成物はコミットした｡\n原本は config/ に置く｡\n\n" +
			"対象の文は「設定を生成します｡原本を編集しました」\n"
		if got := Check(ParseDocument("t.md", src), rs); hasRule(got, "style-mix") {
			t.Errorf("style-mix は出ないはず: %v", findingIDs(got))
		}
	})

	// writing-feedback が inbox に書く形｡原文は引用ブロックに入れる｡
	t.Run("inbox の原文を混在に数えない", func(t *testing.T) {
		src := "## 結論より先に却下案の比較が来ている\n\n" +
			"- 指摘:\n" +
			"  > 帰結の形に書き直してください｡\n" +
			"- 返信:\n" +
			"  > 判断に効く帰結の形に書き直しました｡読み手が選べる内容です｡\n" +
			"  > 手順も足しました｡残りは次の PR で直します｡\n" +
			"- 対象の文:\n" +
			"  > 片付けるためのコマンドで、印の付いた session だけを閉じ、印の無い session は rex に触れずに拒否する｡\n" +
			"  > バイナリは ~/.cache/agents-daemon/bin/agents-daemon に置く｡\n" +
			"  > statusline と dream サブコマンドが ~/.cache を読む｡\n"
		if got := Check(ParseDocument("t.md", src), rs); hasRule(got, "style-mix") {
			t.Errorf("style-mix は出ないはず: %v", findingIDs(got))
		}
	})

	t.Run("である体の中のですます文を拾う", func(t *testing.T) {
		src := strings.Repeat("設定は原本から生成する｡\n", 13) +
			"dotfiles は chezmoi で管理します｡\n" +
			"シークレットは 1Password で管理します｡\n" +
			"ツールは aqua で管理します｡\n"
		got := Check(ParseDocument("t.md", src), rs)
		n := 0
		for _, f := range got {
			if f.RuleID != "style-mix" {
				continue
			}
			n++
			if !strings.HasSuffix(f.Excerpt, "管理します") {
				t.Errorf("ですます体の文を指すはず: %q", f.Excerpt)
			}
		}
		if n != 3 {
			t.Errorf("style-mix の件数 = %d, want 3 (findings=%v)", n, findingIDs(got))
		}
	})

	t.Run("ですます体の中のである文を拾う", func(t *testing.T) {
		src := strings.Repeat("通信先を確認します｡\n", 10) +
			"コマンドごとの通信先は docs/network.md にある｡\n" +
			"不明な点は issue で質問してください｡\n"
		got := Check(ParseDocument("t.md", src), rs)
		n := 0
		for _, f := range got {
			if f.RuleID != "style-mix" {
				continue
			}
			n++
			if !strings.HasSuffix(f.Excerpt, "にある") {
				t.Errorf("である体の文を指すはず: %q", f.Excerpt)
			}
		}
		if n != 1 {
			t.Errorf("style-mix の件数 = %d, want 1 (findings=%v)", n, findingIDs(got))
		}
	})

	t.Run("途中で折り返した文の切れ端を混在に数えない", func(t *testing.T) {
		polite := "原本を生成します｡\n検証も行います｡\n結果を出力します｡\n鍵は要りません｡\n\n"
		for _, src := range []string{
			polite + "Crossref (`api.crossref.org`、鍵なし) に問い合わせ、一致したもの (接頭辞を除いた\n末尾の一致を含む) だけ補います｡\n",
			polite + "- 一致したもの (接頭辞を除いた\n  末尾の一致を含む) だけ補います｡\n",
			polite + "接頭辞を除いた\n`title` で照合します｡\n",
		} {
			if got := Check(ParseDocument("t.md", src), rs); hasRule(got, "style-mix") {
				t.Errorf("style-mix は出ないはず: %q %v", src, findingIDs(got))
			}
		}
	})

	t.Run("つながない行の文体は数える", func(t *testing.T) {
		polite := "原本を生成します｡\n検証も行います｡\n結果を出力します｡\n鍵は要りません｡\n\n"
		for name, src := range map[string]string{
			"句点の無い一文改行":  polite + "原本を編集した\n結果を出力します\n",
			"表示でも改行される行": polite + "原本を編集した  \n結果を出力します｡\n",
			"コードブロックの前":  polite + "原本を編集した\n```\nmake\n```\n結果を出力します｡\n",
			"箇条書きの別の項目":  polite + "- 原本を編集した\n- 結果を出力します｡\n",
			"折り返しの後の文":   polite + "原本を編集して\n`make`｡結果を出力した｡\n",
		} {
			if got := Check(ParseDocument("t.md", src), rs); !hasRule(got, "style-mix") {
				t.Errorf("%s: style-mix を検出するはず: %v", name, findingIDs(got))
			}
		}
	})

	t.Run("文数が少なければ拾わない", func(t *testing.T) {
		src := "設定を生成する｡\nこの節は補足です｡\n"
		if got := Check(ParseDocument("t.md", src), rs); hasRule(got, "style-mix") {
			t.Errorf("style-mix は出ないはず: %v", findingIDs(got))
		}
	})
}

// parseFocused は Focus を指定した文書を作る｡
func parseFocused(src string, lines ...int) *Document {
	doc := ParseDocument("t.md", src)
	doc.Focus = map[int]bool{}
	for _, n := range lines {
		doc.Focus[n] = true
	}
	return doc
}

func TestCheckFocus(t *testing.T) {
	rs := loadTestRules(t)

	t.Run("Focus の外の漏出フレーズは拾わない", func(t *testing.T) {
		src := "ご指示のとおり、設定を分割した｡\n\n原本は config/ に置く｡\n"
		if got := Check(parseFocused(src, 3), rs); hasRule(got, "process-leak") {
			t.Errorf("process-leak は出ないはず: %v", findingIDs(got))
		}
		if got := Check(parseFocused(src, 1), rs); !hasRule(got, "process-leak") {
			t.Errorf("process-leak を検出するはず: %v", findingIDs(got))
		}
	})

	t.Run("語尾の連続は末尾の文だけが Focus でも拾う", func(t *testing.T) {
		src := "設定は原本から生成している｡\n" +
			"生成物はコミットしている｡\n" +
			"検証は pre-commit で実施している｡\n\n" +
			"原本は config/ に置く｡\n"
		if got := Check(parseFocused(src, 3), rs); !hasRule(got, "sentence-ending-repeat") {
			t.Errorf("sentence-ending-repeat を検出するはず: %v", findingIDs(got))
		}
		if got := Check(parseFocused(src, 5), rs); hasRule(got, "sentence-ending-repeat") {
			t.Errorf("sentence-ending-repeat は出ないはず: %v", findingIDs(got))
		}
	})

	t.Run("文体の混在は例の上限より後ろの Focus の文も拾う", func(t *testing.T) {
		src := strings.Repeat("設定を生成する｡\n", 11) + strings.Repeat("この節は補足です｡\n", 6)
		got := Check(parseFocused(src, 17), rs)
		var lines []int
		for _, f := range got {
			if f.RuleID == "style-mix" {
				lines = append(lines, f.Line)
			}
		}
		if len(lines) != 1 || lines[0] != 17 {
			t.Errorf("style-mix の行 = %v, want [17]", lines)
		}
		if got := Check(parseFocused(src, 1), rs); hasRule(got, "style-mix") {
			t.Errorf("多数派の行だけが Focus なら style-mix は出ないはず: %v", findingIDs(got))
		}
	})

	t.Run("文体の混在は折り返した文の 2 行目だけが Focus でも拾う", func(t *testing.T) {
		src := strings.Repeat("設定を生成する｡\n", 5) + "この節は、読む順序を示す\n補足です｡\n"
		if got := Check(parseFocused(src, 7), rs); !hasRule(got, "style-mix") {
			t.Errorf("style-mix を検出するはず: %v", findingIDs(got))
		}
	})

	t.Run("比喩の反復は Focus の行に目印があれば拾う", func(t *testing.T) {
		src := "いわば設定の原本である｡\nたとえるなら金型に近い｡\n言ってみれば工場のようなものだ｡\n原本は config/ に置く｡\n"
		got := Check(parseFocused(src, 3), rs)
		if !hasRule(got, "metaphor-repeat") {
			t.Errorf("metaphor-repeat を検出するはず: %v", findingIDs(got))
		}
		if got := Check(parseFocused(src, 4), rs); hasRule(got, "metaphor-repeat") {
			t.Errorf("metaphor-repeat は出ないはず: %v", findingIDs(got))
		}
	})

	t.Run("Focus の外の表示されない太字は拾わない", func(t *testing.T) {
		src := "次に**「文書の立場」**を決める｡\n\n原本は config/ に置く｡\n"
		if got := Check(parseFocused(src, 3), rs); hasRule(got, "bold-not-rendered") {
			t.Errorf("bold-not-rendered は出ないはず: %v", findingIDs(got))
		}
		if got := Check(parseFocused(src, 1), rs); !hasRule(got, "bold-not-rendered") {
			t.Errorf("bold-not-rendered を検出するはず: %v", findingIDs(got))
		}
	})

	t.Run("Focus が空なら何も拾わない", func(t *testing.T) {
		src := "ご指示のとおり、設定を分割した｡\n"
		if got := Check(parseFocused(src), rs); len(got) != 0 {
			t.Errorf("findings = %v, want 空", findingIDs(got))
		}
	})

	t.Run("Focus が nil なら文書全体を見る", func(t *testing.T) {
		src := "ご指示のとおり、設定を分割した｡\n"
		if got := Check(ParseDocument("t.md", src), rs); !hasRule(got, "process-leak") {
			t.Errorf("process-leak を検出するはず: %v", findingIDs(got))
		}
	})
}

func TestCheckMetaphorRepeat(t *testing.T) {
	rs := loadTestRules(t)

	t.Run("目印が閾値を超えたら拾う", func(t *testing.T) {
		src := "いわば設定の原本である｡\nたとえるなら金型に近い｡\n言ってみれば工場のようなものだ｡\n"
		got := Check(ParseDocument("t.md", src), rs)
		if !hasRule(got, "metaphor-repeat") {
			t.Errorf("metaphor-repeat を検出するはず: %v", findingIDs(got))
		}
		for _, f := range got {
			if f.RuleID == "metaphor-repeat" && f.Severity != SeverityWarn {
				t.Errorf("severity = %q, want %q", f.Severity, SeverityWarn)
			}
		}
	})

	t.Run("1 箇所なら拾わない", func(t *testing.T) {
		src := "いわば設定の原本である｡\n"
		if got := Check(ParseDocument("t.md", src), rs); hasRule(got, "metaphor-repeat") {
			t.Errorf("metaphor-repeat は出ないはず: %v", findingIDs(got))
		}
	})
}
