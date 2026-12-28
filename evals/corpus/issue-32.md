## 背景

GitHub などの Markdown では､`**` のすぐ内側が記号 (「」『』（）や句点､バッククォート) で､
すぐ外側が文字だと､太字にならず `**` がそのまま表示される｡

```markdown
次に**「文書の立場」**を決める｡
```

[nanaism/yomiyasu](https://github.com/nanaism/yomiyasu) (MIT) の `scripts/yomiyasu_lint.py` は､
この形を `bold_not_rendered` として検出し､直し方の案を出す (222〜531 行目)｡
このリポジトリには同等の検査が無い｡文章の癖ではなく Markdown の表示の不具合で､読み手にそのまま見える｡

## yomiyasu の直し方の優先順

1. かっこごと太字にしているなら､かっこの内側だけを太字にする (`「**文書の立場**」`)
2. 太字の終わりが句読点なら､句読点を太字の外へ出す
3. どちらもできなければ､`**` の外側の文字に接する側へ半角スペースを入れる

## 決めること

- 置き場｡直し方が 1 つに決まらないので prh には載らない｡候補は writing-gate (Go への移植が要る) と
  proofreader の点検観点 (機械検出なし) の 2 つ
- writing-gate に置く場合の severity｡表示が崩れるので error の候補だが､Stop hook が完了を止める重さになる
- 判定の範囲｡yomiyasu は CommonMark と GFM の両方で太字になる形だけを正しいとみなす (`_bold_can_open` / `_bold_can_close`)
- 半角句読点「｡､」を記号として扱うこと｡Unicode の category は P なので yomiyasu の判定でも記号に入る

## 確認

yomiyasu の `tests/fixtures/bold_regressions.json` と `tests/test_bold_multiline.py` に回帰ケースがある｡
移植するならこれをテストの入力に使う｡

## 出典の記載

`crediting-sources` skill に従い､writing-gate に置くなら `writing-gate/README.md` の `## 出典` 節と
`ACKNOWLEDGMENTS.md` に書く｡ロジックを移植する場合は MIT の著作権表示を残す｡

## 参考

- 記事: <https://zenn.dev/algoartis/articles/0b1c731881b25c>
- yomiyasu の `SKILL.md`「装飾記号と不要な空白の排除」節
