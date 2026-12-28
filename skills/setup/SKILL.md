---
name: setup
description: >-
  japanese-writer plugin の自動準備 (SessionStart hook による writing-gate のビルド) が失敗したとき、
  Stop hook が「writing-gate が見つかりません」と知らせたとき、
  「セットアップして」「writing-gate をビルドして」と言われたときに使う。
---

# setup

plugin の準備が済んでいるかを点検し、欠けがあれば準備し直す。
実体は `scripts/setup.sh` で、本 skill はそれを実行して結果を利用者へ返す。

writing-gate の用意は、普段は SessionStart hook が plugin の data ディレクトリ
(`${CLAUDE_PLUGIN_DATA}`) へ自動で行う。install と update の後に本 skill を呼ぶ必要はない。
hook は plugin の版の Release からビルド済みのバイナリを取り、plugin と一緒に配る sha256 と合えば使う。
取れないときと合わないときは go でビルドする。出力の `Release から writing-gate を取れませんでした` と
`sha256 が release-binaries.sha256 と合いません` は、その後に go のビルドへ切り替えた知らせで、失敗ではない。

## Step 1: 点検し、欠けがあれば準備し直す

data ディレクトリは Bash の環境変数に入っていないので、前置きして渡す。
まず `--check` で点検する。何も書き込まないので、sandbox の中でもそのまま動く。

```bash
CLAUDE_PLUGIN_DATA="${CLAUDE_PLUGIN_DATA}" "${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh" --check
```

stdout と stderr をそのまま読む。

- 終了コード 0: hook の準備が済んでいる。ビルドし直さずに Step 3 へ進む
- それ以外: `欠け:` の行と前提コマンドの結果を読んで利用者へ伝え、`--check` を外して準備し直す

```bash
CLAUDE_PLUGIN_DATA="${CLAUDE_PLUGIN_DATA}" "${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh"
```

準備し直した結果は、終了コード 0 なら Step 3 へ、それ以外は Step 2 へ進む。
前提コマンドが欠けて `--check` が落ちたときは、準備し直しても同じ所で止まるので Step 2 の表に従う。

## Step 2: 失敗の種類ごとに返す

| 出力に含まれる文言 | 意味 | 利用者へ返すこと |
| ---- | ---- | ---- |
| `前提コマンドが不足しています` | go / npx / jq のどれかが PATH に無い | 足りないコマンド名と用途 (出力にある) をそのまま伝える。インストールは利用者の環境の話なので、代わりに入れない |
| `へ書き込めません` | sandbox が data ディレクトリへの書き込みを拒んだ | 出力にある `! CLAUDE_PLUGIN_DATA=… "…/scripts/setup.sh"` の行をそのまま示し、Claude Code のプロンプトに入力すると sandbox の外で実行できると伝える。`dangerouslyDisableSandbox` では回避しない。利用者が `!` で実行しても同じ文言なら、そのディレクトリの所有者と権限の問題として伝える |
| `go build に失敗しました` | Go のビルドが落ちた | 直前に流れた go の出力を要約して伝える。toolchain を取れなかった (オフラインなど) なら、原因を取り除いてから出力にある `! CLAUDE_PLUGIN_DATA=… "…/scripts/setup.sh"` の行を実行するよう案内する |
| `既知の process-leak パターンを拾いません` | 埋め込みルールの破損 | plugin のバージョンを伝え、plugin の不具合として報告するよう案内する。前回のバイナリは残っている |

利用者が `!` で実行した後は、その出力を読んで Step 3 へ進む。

## Step 3: 報告する

最後の実行の出力を要約して返す。

- 前提コマンドの結果
- 点検だけで済んだか、準備し直したか
- `writing-gate` のパス (`${CLAUDE_PLUGIN_DATA}/bin/writing-gate`) と検証の結果
- plugin を更新しても再実行は要らないこと (次のセッションの開始時に hook が準備し直す)

## やらないこと

- 前提コマンドのインストール
- textlint のパッケージ取得。初回の `polish` か `proofread` で `npx` が取りに行く
