#!/bin/bash
set -euo pipefail
# setup.sh
# plugin の準備を手で確かめ直す。通常は SessionStart hook (prepare-data.sh --if-stale) が
# 自動で済ませる。
#
#   1. 前提コマンド (go / npx / jq) の確認
#   2. prepare-data.sh で writing-gate を data ディレクトリへビルドし直し、検証する
#
# --check を付けると 2 を書き込み無しの点検 (prepare-data.sh --check) に置き換える。
# hook の準備が済んだ端末なら、sandbox の中からこれだけで完了と判定できる。
#
# data ディレクトリは CLAUDE_PLUGIN_DATA で受け取る。hook には Claude Code が渡すが、
# Bash tool には渡らないので、SKILL.md が置換した値を前置きして呼ぶ。
#
# Claude Code の sandbox は ~/.claude/plugins への書き込みを拒む。go を起動する前に
# data の bin/ へ書けるかを確かめ、書けなければ sandbox の外で実行するコマンド (`!` 前置) を案内する。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_PATH="$SCRIPT_DIR/$(basename "${BASH_SOURCE[0]}")"

usage() {
  printf 'usage: CLAUDE_PLUGIN_DATA=<data dir> setup.sh [--check]\n' >&2
  printf '  --check  何も書かずに、準備が済んでいるかだけを点検する\n' >&2
}

say() {
  printf 'setup: %s\n' "$1"
}

die() {
  printf 'setup: %s\n' "$1" >&2
  exit 1
}

CHECK=false
while [ "$#" -gt 0 ]; do
  case "$1" in
    --check)
      CHECK=true
      shift
      ;;
    --help | -h)
      usage
      exit 0
      ;;
    *)
      usage
      die "不明なオプション: $1"
      ;;
  esac
done

DATA="${CLAUDE_PLUGIN_DATA:-}"
[ -n "$DATA" ] || die "CLAUDE_PLUGIN_DATA が設定されていません (/japanese-writer:setup から呼ぶか、plugin の data ディレクトリを前置きしてください)"
case "$DATA" in
  /*) ;;
  *) die "CLAUDE_PLUGIN_DATA は絶対パスで渡してください: $DATA" ;;
esac
BIN_DIR="$DATA/bin"

# ---------------------------------------------------------------------------
# 1. 前提コマンド
# ---------------------------------------------------------------------------
missing=()
for cmd in go npx jq; do
  if command -v "$cmd" >/dev/null; then
    say "$cmd: ok ($(command -v "$cmd"))"
  else
    say "$cmd: 見つかりません"
    missing+=("$cmd")
  fi
done
if [ "${#missing[@]}" -gt 0 ]; then
  die "前提コマンドが不足しています: ${missing[*]} (go は writing-gate のビルド、npx と jq は textlint の点検に使う)"
fi

# ---------------------------------------------------------------------------
# --check: 2 を書き込み無しの点検に置き換える
# ---------------------------------------------------------------------------
if [ "$CHECK" = true ]; then
  if ! "$SCRIPT_DIR/prepare-data.sh" --check; then
    die "点検で欠けが見つかりました｡--check を外して実行すると準備し直します"
  fi
  say "点検 ok: 書き込みの要る作業はありません"
  exit 0
fi

# ---------------------------------------------------------------------------
# 2. ビルドと検証
# ---------------------------------------------------------------------------
# die_unwritable PATH ERR -> 書き込み拒否の案内を出して exit 1 する。
# Claude Code の Bash から呼ばれたときは sandbox が原因のことが多いので、sandbox の外で
# 実行し直すコマンドを示す。`!` でも同じなら権限そのものの問題になる。
die_unwritable() {
  printf '%s\n' "$2" >&2
  say "$1 へ書き込めません｡Claude Code の Bash から実行しているなら、sandbox が拒んでいる可能性があります｡"
  say "次のコマンドを Claude Code のプロンプトにそのまま入力すると、sandbox の外で実行できます:"
  printf '\n  ! CLAUDE_PLUGIN_DATA="%s" "%s"\n\n' "$DATA" "$SCRIPT_PATH"
  say "それでも同じなら、$1 の所有者と権限を確認してください"
  exit 1
}

# sandbox に拒まれたときは、go を走らせる前にここで止まる
if ! write_err=$(mkdir -p "$BIN_DIR" 2>&1 && touch "$BIN_DIR/.write-probe" 2>&1); then
  die_unwritable "$BIN_DIR" "$write_err"
fi
rm -f "$BIN_DIR/.write-probe"

# 手で呼ぶのは自動の準備を疑うときなので、入力が同じでもビルドし直す
if ! "$SCRIPT_DIR/prepare-data.sh"; then
  die "writing-gate の準備に失敗しました｡上の出力を確認してください"
fi

say "完了｡plugin を更新したら、次のセッションの開始時に SessionStart hook が準備し直します"
