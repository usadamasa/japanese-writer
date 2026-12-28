#!/usr/bin/env bats
# 実物の writing-gate を、SessionStart hook のビルドから Stop hook の block まで通すテスト
#
# ほかの bats は go と writing-gate を偽物に差し替える。偽物では、prepare-data.sh の検証用の文が
# rules.json のパターンとずれても、hook と writing-gate の間で引数や JSON の形がずれても落ちない。
# 実物をビルドするので時間がかかる。判定の細部は Go のテストに、hook の分岐は各 hook の bats に足す。
bats_require_minimum_version 1.5.0

load lib/hook-test-helpers

REPO_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"

@test "SessionStart hook が建てた writing-gate で、Stop hook は漏出のある md を block し、無い md を通す" {
  # HOME を差し替えても、go の cache は手元のものを使う
  GOCACHE="$(go env GOCACHE)"
  GOMODCACHE="$(go env GOMODCACHE)"
  export GOCACHE GOMODCACHE
  export HOME="$BATS_TEST_TMPDIR/home"
  export CLAUDE_PLUGIN_DATA="$BATS_TEST_TMPDIR/data"
  mkdir -p "$HOME/.claude"
  # 既定の除外の **/tmp/** に fixture の置き場が当たるので、除外を置き換える
  printf '{"exclude":["**/PLAN.md"]}\n' >"$HOME/.claude/writing-gate.json"

  run_hook "$REPO_ROOT/hooks/session-start-prepare.sh" <<<'{"hook_event_name":"SessionStart","source":"startup"}'
  [ "$status" -eq 0 ]
  [ -z "$output" ]

  local doc="$BATS_TEST_TMPDIR/doc.md" transcript="$BATS_TEST_TMPDIR/session.jsonl"
  jq -cn --arg p "$doc" \
    '{type:"assistant",message:{role:"assistant",content:[{type:"tool_use",name:"Write",input:{file_path:$p}}]}}' \
    >"$transcript"
  local input
  input=$(jq -cn --arg t "$transcript" '{transcript_path:$t, stop_hook_active:false}')

  printf '# 配置\n\nご要望に従い、設定を分割した。\n' >"$doc"
  run_hook "$REPO_ROOT/hooks/stop-writing-gate.sh" <<<"$input"
  [ "$status" -eq 0 ]
  [ "$(jq -r '.decision' <<<"$output")" = "block" ]
  [[ "$(jq -r '.reason' <<<"$output")" == *"[process-leak]"* ]]

  printf '# 配置\n\n設定の原本は config/ に置く。\n' >"$doc"
  run_hook "$REPO_ROOT/hooks/stop-writing-gate.sh" <<<"$input"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}
