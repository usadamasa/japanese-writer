#!/usr/bin/env bats
# setup.sh のテスト
#
# 実リポジトリや本物の ~/.claude/plugins/data を巻き込まないよう、plugin root と
# data と HOME を隔離ツリーへ置く。go / npx は PATH 上のモックで置き換え、
# ビルドと検証は呼び出しの記録だけを見る。
bats_require_minimum_version 1.5.0

load lib/plugin-tree-helpers

setup_file() {
  setup_plugin_shared
}

setup() {
  setup_plugin_tree
  SCRIPT_PATH="$ROOT/scripts/setup.sh"
  mock_go
  mock_cmd npx
}

teardown() {
  teardown_plugin_tree
}

# =============================================================================
# 前提
# =============================================================================

@test "前提コマンド (go / npx) が無ければその名前を出して exit 1 し、ビルドしない" {
  for cmd in go npx; do
    mock_go
    mock_cmd npx
    rm "$MOCK_PATH/$cmd"

    run "$SCRIPT_PATH"
    [ "$status" -eq 1 ]
    [[ "$output" == *"$cmd: 見つかりません"* ]]
    [ ! -e "$DATA/bin/writing-gate" ]
  done
}

@test "CLAUDE_PLUGIN_DATA が無ければ exit 1 し、ビルドしない" {
  unset CLAUDE_PLUGIN_DATA

  run "$SCRIPT_PATH"
  [ "$status" -eq 1 ]
  [[ "$output" == *"CLAUDE_PLUGIN_DATA"* ]]
  [ "$(go_calls)" -eq 0 ]
}

# =============================================================================
# ビルドと検証
# =============================================================================

@test "writing-gate を data の bin/ へビルドし、検証まで通して exit 0 する" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  [ -x "$DATA/bin/writing-gate" ]
  [[ "$output" == *"$DATA/bin/writing-gate"* ]]
}

@test "data の bin/ に書けなければ go を起動せず、data を渡す ! 前置のコマンドを出して exit 1 する" {
  mkdir -p "$DATA/bin"
  chmod a-w "$DATA/bin"

  run "$SCRIPT_PATH"
  [ "$status" -eq 1 ]
  [ "$(go_calls)" -eq 0 ]
  [[ "$output" == *"! CLAUDE_PLUGIN_DATA=\"$DATA\" \"$SCRIPT_PATH\""* ]]
}

@test "go build が失敗したら stderr をそのまま流して exit 1 する" {
  mock_go_fail "boom: go.mod requires go >= 9.9"

  run "$SCRIPT_PATH"
  [ "$status" -eq 1 ]
  [[ "$output" == *"go.mod requires go >= 9.9"* ]]
}

@test "入力が前回と同じでもビルドし直す" {
  run "$SCRIPT_PATH"
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 2 ]
}

# =============================================================================
# --check
# =============================================================================

# freeze_writes -> data と HOME と TMPDIR を書き込み禁止にする。--check が何か書けば失敗する
freeze_writes() {
  mkdir -p "$WORKDIR/ro-tmp"
  chmod -R a-w "$DATA" "$HOME" "$WORKDIR/ro-tmp"
  export TMPDIR="$WORKDIR/ro-tmp"
}

@test "--check は準備済みなら書き込みもビルドもせずに exit 0 する" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  freeze_writes

  run "$SCRIPT_PATH" --check
  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 1 ]
  [[ "$output" != *"! CLAUDE_PLUGIN_DATA="* ]]
}

@test "--check は準備が済んでいなければ欠けを出して exit 1 し、! 前置のコマンドを出さない" {
  run "$SCRIPT_PATH" --check
  [ "$status" -eq 1 ]
  [[ "$output" == *"writing-gate"* ]]
  [[ "$output" != *"! CLAUDE_PLUGIN_DATA="* ]]
  [ "$(go_calls)" -eq 0 ]
  [ ! -e "$DATA" ]
}

@test "--check でも前提コマンドが無ければ exit 1 する" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  rm "$MOCK_PATH/npx"

  run "$SCRIPT_PATH" --check
  [ "$status" -eq 1 ]
  [[ "$output" == *"npx"* ]]
}

# =============================================================================
# 引数
# =============================================================================

@test "不明なオプションは usage を出して exit 1 する" {
  run "$SCRIPT_PATH" --bogus
  [ "$status" -eq 1 ]
  [[ "$output" == *"usage"* ]]
}
