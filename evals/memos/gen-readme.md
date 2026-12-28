文書の種類: CLI ツールの README。読み手: 初めて使う開発者

- 名前は logpick。JSON Lines のログから条件に合う行を抜き出す
- jq より速いのが売りではない。時刻の範囲指定とレベルの指定が短く書ける
- インストール: go install example.com/logpick@latest。Go 1.27 以上
- 使い方: logpick --since 2h --level error app.log
- 標準入力も読める
- 時刻のフィールドは既定で ts。--time-field で変えられる
- JSON として読めない行は飛ばして、最後に件数を標準エラーに出す
- --strict を付けると、読めない行で終了コード 2
- 終了コード: 0 は一致あり、1 は一致なし、2 はエラー
- gzip は読めない。zcat とつなぐ
- 1 行の上限は 1 MB
- 設定ファイルはない
