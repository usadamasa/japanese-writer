#!/usr/bin/env bats
# prepare-data.sh のテスト
#
# plugin の data ディレクトリ (${CLAUDE_PLUGIN_DATA}) へ writing-gate と textlint-run.sh を用意する。
# go は PATH 上のモックで置き換え、ビルドは呼び出しの記録だけを見る。
bats_require_minimum_version 1.5.0

load lib/plugin-tree-helpers

setup_file() {
  setup_plugin_shared
}

setup() {
  setup_plugin_tree
  SCRIPT_PATH="$ROOT/scripts/prepare-data.sh"
  mock_go
}

teardown() {
  teardown_plugin_tree
}

# =============================================================================
# 入力の検証
# =============================================================================

@test "CLAUDE_PLUGIN_DATA が無ければ exit 1 し、ビルドしない" {
  unset CLAUDE_PLUGIN_DATA

  run "$SCRIPT_PATH"
  [ "$status" -eq 1 ]
  [[ "$output" == *"CLAUDE_PLUGIN_DATA"* ]]
  [ "$(go_calls)" -eq 0 ]
}

@test "CLAUDE_PLUGIN_DATA が相対パスなら exit 1 する" {
  CLAUDE_PLUGIN_DATA="relative/data" run "$SCRIPT_PATH"
  [ "$status" -eq 1 ]
  [[ "$output" == *"絶対パス"* ]]
  [ "$(go_calls)" -eq 0 ]
}

@test "go が無ければ exit 1 し、data の bin/ にバイナリを置かない" {
  rm "$MOCK_PATH/go"

  run "$SCRIPT_PATH"
  [ "$status" -eq 1 ]
  [[ "$output" == *"go"* ]]
  [ ! -e "$DATA/bin/writing-gate" ]
}

# =============================================================================
# ビルドと検証
# =============================================================================

@test "data の bin/ へビルドし、検証まで通して exit 0 する" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  [ -x "$DATA/bin/writing-gate" ]
  grep -q -- "-C $ROOT" "$WORKDIR/go.log"
}

@test "plugin root には書き込まない" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  [ ! -e "$ROOT/bin" ]
  [ ! -e "$ROOT/tmp" ]
}

@test "検証の probe と一時ファイルを残さない" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  run find "$DATA/tmp" -mindepth 1
  [ -z "$output" ]
}

# 起動したリポジトリの devShell が付けた GOTOOLCHAIN=local を go build に持ち込まない。
# PATH の go が go.mod より古ければ、go が要るバージョンの toolchain を取りに行けるようにする
@test "呼び出し元が GOTOOLCHAIN=local でも go build には GOTOOLCHAIN=auto を渡す" {
  GOTOOLCHAIN=local run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  [ "$(cat "$WORKDIR/go-env.log")" = "auto" ]
}

@test "go build が失敗したら go の原因の行と、data を渡す ! 前置の建て直すコマンドを出して exit 1 する" {
  mock_go_fail "go: download go1.99.0 for darwin/arm64: toolchain not available"

  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 1 ]
  [[ "$output" == *"go: download go1.99.0 for darwin/arm64: toolchain not available"* ]]
  [[ "$output" == *"! CLAUDE_PLUGIN_DATA=\"$DATA\" \"$ROOT/scripts/setup.sh\""* ]]
}

@test "ビルドしたバイナリが既知の漏出パターンを拾えなければ exit 1 し、既存のバイナリを残す" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  cp "$DATA/bin/writing-gate" "$WORKDIR/good-gate"
  mock_go 0

  run "$SCRIPT_PATH"
  [ "$status" -eq 1 ]
  [[ "$output" == *"process-leak"* ]]
  cmp -s "$DATA/bin/writing-gate" "$WORKDIR/good-gate"
}

# =============================================================================
# Release のビルド済みのバイナリ
# =============================================================================

@test "Release のバイナリの sha256 が release-binaries.sha256 と合えば、go を呼ばずに置く" {
  mock_release
  rm "$MOCK_PATH/go"

  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  [ -x "$DATA/bin/writing-gate" ]
  cmp -s "$DATA/bin/writing-gate" "$SHARED_TMPL/fake-gate-1"
  [[ "$(cat "$WORKDIR/curl.log")" == "https://github.com/usadamasa/japanese-writer/releases/download/2026.0102.3/writing-gate-"* ]]
}

@test "Release のバイナリの sha256 が合わなければ使わず、go でビルドする" {
  mock_release
  # Release の物が、release-binaries.sha256 を作ったときと違う中身に入れ替わっている
  printf '#!/bin/bash\necho tampered\n' >"$WORKDIR/curl-body"

  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  [[ "$output" == *"sha256 が release-binaries.sha256 と合いません"* ]]
  [ "$(go_calls)" -eq 1 ]
  run ! grep -q tampered "$DATA/bin/writing-gate"
}

@test "Release から取れなければ go でビルドする" {
  mock_release
  printf 'curl: (22) The requested URL returned error: 404\n' >"$WORKDIR/curl-fail"

  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Release から writing-gate を取れませんでした"* ]]
  [ "$(go_calls)" -eq 1 ]
  [ -x "$DATA/bin/writing-gate" ]
}

@test "release-binaries.sha256 が無ければ Release を見に行かず、go でビルドする" {
  mock_release
  rm "$ROOT/release-binaries.sha256"

  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  [ "$(curl_calls)" -eq 0 ]
  [ "$(go_calls)" -eq 1 ]
}

@test "Release の物を使えず go も無ければ exit 1 し、data の bin/ にバイナリを置かない" {
  mock_release
  printf '#!/bin/bash\necho tampered\n' >"$WORKDIR/curl-body"
  rm "$MOCK_PATH/go"

  run "$SCRIPT_PATH"
  [ "$status" -eq 1 ]
  [[ "$output" == *"go が見つかりません"* ]]
  [ ! -e "$DATA/bin/writing-gate" ]
}

@test "--if-stale は入力が前回と同じなら Release も見に行かない" {
  mock_release
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]

  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  [ "$(curl_calls)" -eq 1 ]
}

# =============================================================================
# --if-stale
# =============================================================================

@test "--if-stale は入力が前回のビルドと同じならビルドしない" {
  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 1 ]

  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 1 ]
}

@test "--if-stale は Go のソースが変わったらビルドし直す" {
  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  printf '\n// changed\n' >>"$ROOT/writing-gate/main.go"

  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 2 ]
}

@test "--if-stale は埋め込みルール (rules.json) が変わったらビルドし直す" {
  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  printf '\n' >>"$ROOT/writing-gate/internal/rules/rules.json"

  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 2 ]
}

@test "--if-stale は plugin root の場所が変わっても入力が同じならビルドしない" {
  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  mv "$ROOT" "$WORKDIR/plugin-next"

  run "$WORKDIR/plugin-next/scripts/prepare-data.sh" --if-stale
  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 1 ]
}

@test "--if-stale でもバイナリが消えていればビルドする" {
  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  rm "$DATA/bin/writing-gate"

  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 2 ]
  [ -x "$DATA/bin/writing-gate" ]
}

@test "--if-stale 無しなら入力が同じでもビルドする" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]

  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 2 ]
}

@test "検証に失敗したビルドは stamp を残さず、次の --if-stale でビルドし直す" {
  mock_go 0
  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 1 ]
  mock_go 1

  run "$SCRIPT_PATH" --if-stale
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

@test "--check は準備済みなら何も書かずに exit 0 し、ビルドしない" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  freeze_writes

  run "$SCRIPT_PATH" --check
  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 1 ]
}

@test "--check はバイナリが無ければその旨を出して exit 1 し、data を作らない" {
  run "$SCRIPT_PATH" --check
  [ "$status" -eq 1 ]
  [[ "$output" == *"writing-gate"* ]]
  [ "$(go_calls)" -eq 0 ]
  [ ! -e "$DATA" ]
}

@test "--check はビルドの入力が前回と違えば exit 1 する" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  printf '\n' >>"$ROOT/writing-gate/internal/rules/rules.json"
  freeze_writes

  run "$SCRIPT_PATH" --check
  [ "$status" -eq 1 ]
  [[ "$output" == *"前回のビルドと違"* ]]
  [ "$(go_calls)" -eq 1 ]
}

@test "--check は置かれたバイナリが既知の漏出パターンを拾えなければ exit 1 する" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  ln -f "$SHARED_TMPL/fake-gate-0" "$DATA/bin/writing-gate"
  freeze_writes

  run "$SCRIPT_PATH" --check
  [ "$status" -eq 1 ]
  [[ "$output" == *"process-leak"* ]]
}

@test "--check は data の textlint-run.sh が古ければ exit 1 する" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  printf '\n# 追記\n' >>"$ROOT/scripts/textlint-run.sh"
  freeze_writes

  run "$SCRIPT_PATH" --check
  [ "$status" -eq 1 ]
  [[ "$output" == *"欠け: data の textlint-run.sh"* ]]
  [ "$(go_calls)" -eq 1 ]
}

@test "--check は欠けが複数あればすべて出す" {
  run "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
  printf '\n' >>"$ROOT/writing-gate/internal/rules/rules.json"
  printf '\n# 追記\n' >>"$ROOT/scripts/textlint-run.sh"
  freeze_writes

  run "$SCRIPT_PATH" --check
  [ "$status" -eq 1 ]
  [[ "$output" == *"前回のビルドと違"* ]]
  [[ "$output" == *"欠け: data の textlint-run.sh"* ]]
}

# =============================================================================
# textlint-run.sh
# =============================================================================

@test "--if-stale でビルドしないときも textlint-run.sh は新しい版の内容に揃える" {
  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  printf '\n# 追記\n' >>"$ROOT/scripts/textlint-run.sh"

  run "$SCRIPT_PATH" --if-stale
  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 1 ]
  [ -x "$DATA/bin/textlint-run.sh" ]
  cmp -s "$ROOT/scripts/textlint-run.sh" "$DATA/bin/textlint-run.sh"
}

# =============================================================================
# 同時に動くほかのビルド
#
# mv と cp のモックが割り込んで、ほかのビルドを演じる
# =============================================================================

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

@test "同時に動く古いバージョンのビルドに上書きされても、今の成果物を置いて 0 で終わる" {
  mock_old_build_after_mv 1

  run --separate-stderr "$SCRIPT_PATH"

  [ "$status" -eq 0 ]
  [ "$(cat "$WORKDIR/old-builds-left")" -eq 0 ]
  assert_current_artifacts
}

@test "上書きされ続けたら非 0 で終わり理由を stderr に出す。次の --if-stale が建て直す" {
  mock_old_build_after_mv 100

  run --separate-stderr "$SCRIPT_PATH"

  [ "$status" -ne 0 ]
  [[ "$stderr" == *"ほかのビルド"* ]]

  rm "$MOCK_PATH/mv"
  "$SCRIPT_PATH" --if-stale
  assert_current_artifacts
}

# mock_old_build_after_cmp TIMES -> 置いた writing-gate の比較が済んだ直後に、古いバージョンのビルドが
# 自分のバイナリと stamp を上書きする。割り込むのは最初の TIMES 回だけ
mock_old_build_after_cmp() {
  printf '%s\n' "$1" >"$WORKDIR/old-builds-left"
  cat >"$MOCK_PATH/cmp" <<'EOF'
#!/bin/bash
"$SHARED_WRAP/cmp" "$@"
status=$?
left=$(cat "$WORKDIR/old-builds-left")
if [ "${!#}" = "$DATA/bin/writing-gate" ] && [ "$status" -eq 0 ] && [ "$left" -gt 0 ]; then
  echo "$((left - 1))" >"$WORKDIR/old-builds-left"
  for name in writing-gate .inputs.cksum; do
    echo "old $name" >"$DATA/bin/$name.old"
    chmod +x "$DATA/bin/$name.old"
    "$SHARED_WRAP/mv" -f "$DATA/bin/$name.old" "$DATA/bin/$name"
  done
fi
exit "$status"
EOF
  chmod +x "$MOCK_PATH/cmp"
}

@test "比較と stamp の書き込みの間に古いビルドがバイナリを置いても、今の成果物を置き直して 0 で終わる" {
  mock_old_build_after_cmp 1

  run --separate-stderr "$SCRIPT_PATH"

  [ "$status" -eq 0 ]
  [ "$(cat "$WORKDIR/old-builds-left")" -eq 0 ]
  assert_current_artifacts
}

@test "比較の後に上書きされ続けたら非 0 で終わり、古いバイナリに今の stamp を残さない。次の --if-stale が建て直す" {
  mock_old_build_after_cmp 100

  run --separate-stderr "$SCRIPT_PATH"

  [ "$status" -ne 0 ]
  [[ "$stderr" == *"ほかのビルド"* ]]
  [ "$(cat "$DATA/bin/writing-gate")" = "old writing-gate" ]
  [ ! -e "$DATA/bin/.inputs.cksum" ]

  rm "$MOCK_PATH/cmp"
  "$SCRIPT_PATH" --if-stale
  assert_current_artifacts
}

# 複製と置き換えの間に、同じスクリプトのもう 1 回の実行が始まって終わる
@test "textlint-run.sh の複製がほかのビルドと重なっても 0 で終わる" {
  cat >"$MOCK_PATH/cp" <<'EOF'
#!/bin/bash
"$SHARED_WRAP/cp" "$@" || exit
if [ ! -e "$WORKDIR/other-build.log" ]; then
  "$ROOT/scripts/prepare-data.sh" >"$WORKDIR/other-build.log" 2>&1
fi
EOF
  chmod +x "$MOCK_PATH/cp"
  export ROOT

  run --separate-stderr "$SCRIPT_PATH"

  [ "$status" -eq 0 ]
  [ "$(go_calls)" -eq 2 ]
  assert_current_artifacts
}

# =============================================================================
# 引数
# =============================================================================

@test "不明なオプションは usage を出して exit 1 する" {
  run "$SCRIPT_PATH" --bogus
  [ "$status" -eq 1 ]
  [[ "$output" == *"usage"* ]]
}
