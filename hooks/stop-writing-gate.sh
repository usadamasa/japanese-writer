#!/bin/bash
set -euo pipefail
# stop-writing-gate.sh
# Stop hook: このセッションで書いた markdown を機械点検し、重大な指摘が残っていれば
# 完了をブロックする。
#
# 書き手への指示 (CLAUDE.md / skill) は長い会話で薄まる。文章規範を守らせる最後の砦を
# 執筆の後段に置き、生成物そのものを見て判定する。
#
# 点検は Go 実装 (cmd/writing-gate) が行う。npx textlint を通すと完了のたびに数秒
# 待たされるため、ここでは文書全体の集計と漏出フレーズだけを見る。語彙・表記の点検は
# proofread skill の担当で、そちらは明示的に呼ぶ。
#
# ブロックのループは stop_hook_active で止める。2 度目の Stop では判定しない。
# バイナリが無いときは止めず、md を書いたセッションでだけ利用者へ知らせる。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck disable=SC2034 # Used by sourced hook-logger.sh
HOOK_NAME="stop-writing-gate"
# shellcheck disable=SC1091 # Dynamically resolved path
source "$SCRIPT_DIR/lib/hook-logger.sh"

INPUT=$(cat)

read -r TRANSCRIPT_PATH STOP_HOOK_ACTIVE < <(
  printf '%s' "$INPUT" | jq -r '[(.transcript_path // ""), (.stop_hook_active // false | tostring)] | @tsv'
)

# 直前の Stop で既にブロックしている。同じ指摘で往復させない。
if [ "$STOP_HOOK_ACTIVE" = "true" ]; then
  log_skip "stop_hook_active"
  exit 0
fi

if [ -z "$TRANSCRIPT_PATH" ] || [ ! -f "$TRANSCRIPT_PATH" ]; then
  log_skip "transcript がありません"
  exit 0
fi

# バイナリは SessionStart hook が data ディレクトリへビルドする (plugin root は版ごとに変わる)
BIN="${CLAUDE_PLUGIN_DATA:-}/bin/writing-gate"
if [ -z "${CLAUDE_PLUGIN_DATA:-}" ] || [ ! -x "$BIN" ]; then
  # 未ビルドだと文章のゲートが丸ごと無効になる。md を書いたセッションでは黙って通さず、
  # その事実を systemMessage で利用者へ知らせる。文書の不備ではないので完了は止めない。
  # 判定は gate の editTools と .md 接尾辞に合わせる。除外と gate-off はバイナリにしか無いため見ず、
  # 知らせすぎる側に倒す。
  if ! WROTE_MD=$(jq -nR '
      any(inputs | fromjson? | objects
        | select((.type == "user" and (.isMeta | not)) | not)
        | .message.content? | arrays | .[] | objects
        | select(.type == "tool_use" and (.name | IN("Write", "Edit", "MultiEdit", "NotebookEdit")))
        | .input.file_path? | strings;
        endswith(".md"))' < "$TRANSCRIPT_PATH" 2>&1); then
    log_error "transcript から markdown の書き込みを判定できません: $WROTE_MD"
    exit 0
  fi
  if [ "$WROTE_MD" = "true" ]; then
    jq -cn --arg m "writing-gate が見つかりません ($BIN)｡このセッションで書いた markdown は点検されていません｡セッション開始時の自動ビルドが失敗しています｡/japanese-writer:setup を実行して原因を確認してください｡" \
      '{"systemMessage":$m}'
  fi
  exit 0
fi

# 点検自体が失敗したときは、その理由を出して通す。文章の不備ではないため止めない。
if ! GATE_OUT=$("$BIN" gate --transcript "$TRANSCRIPT_PATH" 2>&1); then
  log_error "writing-gate の実行に失敗しました: $GATE_OUT"
  exit 0
fi

# 指摘が無いときは {} が返る。そのまま出しても害はないが、Claude Code の
# 出力欄を汚さないよう握っておく。
if [ "$(printf '%s' "$GATE_OUT" | jq -r '.decision // ""')" != "block" ]; then
  exit 0
fi

# ルールファイル (prh-*.yml, writing-gate の rules.json) を持つリポジトリが今の cwd と
# 違う場合がある。その場でルールを直そうとして git 書き込みを guard hook に拒まれる
# (cd は cwd の字面が合わず sandbox 内に落ち、-C 前置は照合から外れる) ため、
# ここで別セッションへの引き継ぎを案内する。
HANDOFF_NOTE='ルールファイルを持つリポジトリが今の cwd と違うときは、そのリポジトリを cwd にした別セッションを立てて直す (git -C や cd での代用は guard hook が拒む)｡'
GATE_OUT=$(printf '%s' "$GATE_OUT" | jq -c --arg note "$HANDOFF_NOTE" '.reason = (.reason // "") + "\n\n" + $note')

printf '%s\n' "$GATE_OUT"
exit 0
