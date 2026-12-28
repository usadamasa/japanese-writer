## 症状

`textlint-check` の autofix が句点を全角 `。` から半角 `｡` (U+FF61) へ変換したあと、再 lint の
`ja-technical-writing/sentence-length` が段落全体を 1 文として数える｡
各文は 100 字未満なのに「150〜300 字の文がある」という指摘が出て、`remaining_issues` の件数が水増しされる｡

同じ原因とみられる誤検出が `ja-technical-writing/no-doubled-joshi` にも出る
(句点をまたいだ別の文の助詞を重複として数える)｡

## 再現

japanese-writer `2026.0930.0` (gitCommitSha `698ca7f3`)、config は同梱の `configs/base.textlintrc.json`｡
orm-discovery-mcp-go の md 19 ファイルへ `japanese-writer:proofread` を適用したところ、
proofreader subagent のうち 10 本以上が独立に同じ誤検出を報告した｡

`.claude/rules/core-architecture.md` の例:

```
{"line":12,"column":174,"message":"Line 12 sentence length(126) exceeds the maximum sentence length of 120."}
{"line":24,"column":575,"message":"Line 24 sentence length(227) exceeds the maximum sentence length of 120."}
{"line":44,"column":1260,"message":"Line 44 sentence length(172) exceeds the maximum sentence length of 120."}
{"line":49,"column":1447,"message":"Line 49 sentence length(222) exceeds the maximum sentence length of 120."}
```

`column` が物理行の長さを大きく超えており、報告された文字数は段落全体の長さと一致する｡
line 12 の段落は 2 文、line 24 は 4 文で、個々の文は 120 字に収まっている｡

## 原因 (推定)

`base.textlintrc.json` は `ja-no-mixed-period` にだけ `periodMark: "｡"` を設定している｡
`sentence-length` は `max: 120` だけで、文の区切り文字を指定していない｡
`sentence-length` が使う sentence-splitter の既定の区切り文字に半角句点 `｡` は含まれないため、
autofix 後の本文では段落の終わりまでが 1 文になる｡
`no-doubled-joshi` も区切り文字 (`separatorCharacters`) が既定値のままになっている｡

区切り文字のオプション名と既定値は、textlint-rule-sentence-length / textlint-rule-no-doubled-joshi の
現行バージョンで未確認｡修正時に確かめる｡

## 影響

- `remaining_issues` の件数が実態より多く出るので、件数を品質の目安にできない
- proofreader subagent が毎回「誤検出の疑い」を Tier 3 として報告し、本物の警告が埋もれる
- 本文を直しても指摘は消えない

## 修正の方向

- `sentence-length` と `no-doubled-joshi` の区切り文字に `｡` を加える
- 句点を文の区切りとして使うほかのルール (`max-comma`、`max-ten` など) も、`｡` `､` を認識するか点検する
- 半角句読点の本文で、2 文の段落が 1 文として数えられないことを確かめるテストを足す
