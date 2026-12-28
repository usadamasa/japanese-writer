#!/usr/bin/env bats
# scripts/plugin-build.sh のテスト。
# prepare-data.sh を --if-stale 無しで呼び、終了コードと stderr をそのまま返すことだけを見る。
# ビルドの中身は prepare-data.bats で見る。go は PATH 上のモックで置き換える。
bats_require_minimum_version 1.5.0

load lib/plugin-tree-helpers

setup_file() {
  setup_plugin_shared
}

setup() {
  setup_plugin_tree
  ENTRY="$ROOT/scripts/plugin-build.sh"
  mock_go
  # 呼ぶ側の cwd は plugin の root とは限らない
  cd "$WORKDIR" || return
}

teardown() {
  teardown_plugin_tree
}

@test "plugin-build: 成果物を全部ビルドして 0 で終わる" {
  run --separate-stderr "$ENTRY"

  [ "$status" -eq 0 ]
  cmp "$SHARED_TMPL/fake-gate-1" "$DATA/bin/writing-gate"
  cmp "$ROOT/scripts/textlint-run.sh" "$DATA/bin/textlint-run.sh"
}

# 前回のビルドが残っていると、--if-stale を付けた呼び出しは失敗に気づかず 0 で終わる
@test "plugin-build: 前回の成果物が残っていても、ビルドの失敗は非 0 で終わり理由を stderr に出す" {
  "$ENTRY"
  mock_go_fail "stub build error"

  run --separate-stderr "$ENTRY"

  [ "$status" -ne 0 ]
  [[ "$stderr" == *"stub build error"* ]]
}
