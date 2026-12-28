#!/usr/bin/env bats
# scripts/plugin-build.sh のテスト。
# go は PATH 上のモックで置き換える。同時に動くほかのビルドは、mv と cp のモックが割り込んで演じる。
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

# assert_current_artifacts -> data の成果物が、この plugin root からビルドしたものと同じか
assert_current_artifacts() {
  cmp "$SHARED_TMPL/fake-gate-1" "$DATA/bin/writing-gate"
  cmp "$ROOT/scripts/textlint-run.sh" "$DATA/bin/textlint-run.sh"
  [ -x "$DATA/bin/writing-gate" ]
  [ -x "$DATA/bin/textlint-run.sh" ]
}

# mock_old_build_after_mv TIMES -> writing-gate が置かれた直後に、古いバージョンのビルドが
# 自分の成果物と stamp を上書きする。割り込むのは最初の TIMES 回だけ
mock_old_build_after_mv() {
  printf '%s\n' "$1" >"$WORKDIR/old-builds-left"
  cat >"$MOCK_PATH/mv" <<'EOF'
#!/bin/bash
"$SHARED_WRAP/mv" "$@" || exit
left=$(cat "$WORKDIR/old-builds-left")
if [ "${!#}" = "$DATA/bin/writing-gate" ] && [ "$left" -gt 0 ]; then
  echo "$((left - 1))" >"$WORKDIR/old-builds-left"
  for name in writing-gate textlint-run.sh .inputs.cksum; do
    echo "old $name" >"$DATA/bin/$name.old"
    chmod +x "$DATA/bin/$name.old"
    "$SHARED_WRAP/mv" -f "$DATA/bin/$name.old" "$DATA/bin/$name"
  done
fi
EOF
  chmod +x "$MOCK_PATH/mv"
}

@test "plugin-build: 成果物を全部ビルドして 0 で終わる" {
  run --separate-stderr "$ENTRY"

  [ "$status" -eq 0 ]
  assert_current_artifacts
}

# 前回のビルドが残っていると、--if-stale を付けた呼び出しは失敗に気づかず 0 で終わる
@test "plugin-build: 前回の成果物が残っていても、ビルドの失敗は非 0 で終わり理由を stderr に出す" {
  "$ENTRY"
  mock_go_fail "stub build error"

  run --separate-stderr "$ENTRY"

  [ "$status" -ne 0 ]
  [[ "$stderr" == *"stub build error"* ]]
}

@test "plugin-build: 前回の成果物が残っていても、go が無ければ非 0 で終わり理由を stderr に出す" {
  "$ENTRY"
  rm "$MOCK_PATH/go"

  run --separate-stderr "$ENTRY"

  [ "$status" -ne 0 ]
  [[ "$stderr" == *"go が見つかりません"* ]]
}

@test "plugin-build: 同時に動く古いバージョンのビルドに上書きされても、今の成果物を置いて 0 で終わる" {
  mock_old_build_after_mv 1

  run --separate-stderr "$ENTRY"

  [ "$status" -eq 0 ]
  [ "$(cat "$WORKDIR/old-builds-left")" -eq 0 ]
  assert_current_artifacts
}

@test "plugin-build: 上書きされ続けたら非 0 で終わり理由を stderr に出す。次の --if-stale が建て直す" {
  mock_old_build_after_mv 100

  run --separate-stderr "$ENTRY"

  [ "$status" -ne 0 ]
  [[ "$stderr" == *"ほかのビルド"* ]]

  rm "$MOCK_PATH/mv"
  "$ROOT/scripts/prepare-data.sh" --if-stale
  assert_current_artifacts
}

# 複製と置き換えの間に、同じスクリプトのもう 1 回の実行が始まって終わる
@test "plugin-build: textlint-run.sh の複製がほかのビルドと重なっても 0 で終わる" {
  cat >"$MOCK_PATH/cp" <<'EOF'
#!/bin/bash
"$SHARED_WRAP/cp" "$@" || exit
if [ ! -e "$WORKDIR/other-build.log" ]; then
  "$ROOT/scripts/prepare-data.sh" >"$WORKDIR/other-build.log" 2>&1
fi
EOF
  chmod +x "$MOCK_PATH/cp"
  export ROOT

  run --separate-stderr "$ENTRY"

  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 2 ]
  assert_current_artifacts
}
