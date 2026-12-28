## 背景

[nanaism/yomiyasu](https://github.com/nanaism/yomiyasu) (MIT) の `scripts/yomiyasu_lint.py` は､
中身を足さない前置きと定型の結びを検出している (`FILLER_PATTERNS`､68〜76 行目)｡
`japanese-tech-writing` の Phase 2.12.2 は「重要なのは」「に他ならない」を規範として禁じているが､機械検出は無い｡
`@textlint-ja/preset-ai-writing` の rule 一覧にも該当する検出は無い｡

## 追加する検出

| 分類 | 表現 |
| ---- | ---- |
| 前置き | 結論から言うと / 正直に言うと / 重要なのは / 避けたいのは |
| 文末のラベル | に他なりません / に他ならない |
| 定型の結び | いかがでしたでしょうか / ぜひ〜してみてください / 参考になれば幸いです |

## 方針

- 置き場は `skills/textlint-check/configs/prh-prose.yml`｡検出のみで autofix はしない
- 「重要なのは」は評価そのものを担う場合がある｡Phase 2.11 は主張の様式を宣言する前置きを許しているので､
  メッセージには「削っても主張が変わらないときだけ削り､評価を担うなら述語へ移す」と書く
- である体の文書で出る形 (「に他ならない」) も拾う｡yomiyasu はですます体だけを見ている
- 追加の手順は `writing-feedback` skill の Step 3 と Step 4 に従う

## 確認

- 直したい文を拾うこと
- このリポジトリの `.md` 全体で誤検出が増えないこと｡規範を例示する `phase2-norms.md` は prh を無効化していないので､
  悪い例として載せている「重要なのは」「に他ならない」が指摘として出る (#36 で 4 件増えた)｡
  prh を無効化しているのは `japanese-tech-writing/SKILL.md` だけ

## 出典の記載

`crediting-sources` skill に従い､`skills/textlint-check/SKILL.md` の `## 出典` 節と `ACKNOWLEDGMENTS.md` に書く｡

## 参考

- 記事: <https://zenn.dev/algoartis/articles/0b1c731881b25c>
- カタログ: yomiyasu の `references/slop-catalog.md` §6
