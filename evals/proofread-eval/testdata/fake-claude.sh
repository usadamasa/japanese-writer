#!/bin/bash
set -euo pipefail
# claude CLI の代役｡引数から用途を見分け、stream-json を返す｡FAKE_LOG に呼び出しごとの引数を残す｡
plugin=""
printf '%s\n' "$*" >>"$FAKE_LOG"
while [ "$#" -gt 0 ]; do
  case "$1" in
    --plugin-dir) plugin="$2"; shift ;;
  esac
  shift
done
cat >/dev/null

plugins='[]'
if [ -n "$plugin" ]; then
  plugins=$(jq -nc --arg p "$plugin" '[{name: "japanese-writer", path: $p}]')
fi
jq -nc --argjson p "$plugins" '{type: "system", subtype: "init", plugins: $p}'

result() { # COST
  jq -nc --argjson cost "$1" \
    '{type: "result", subtype: "success", is_error: false, result: "ok", total_cost_usd: $cost, num_turns: 3, permission_denials: []}'
}

if [ -n "$plugin" ]; then
  printf 'by-proofread\n' >>draft.md
  jq -nc '{type: "user", message: {content: [{type: "tool_result", content: [{type: "text",
    text: "結果です。\n```json\n{\"tier1_applied\": [], \"tier2_proposals\": [{\"category\": \"段落分割\"}], \"tier3_warnings\": []}\n```"}]}]}}'
  result 0.50
else
  printf 'by-plain\n' >>draft.md
  result 0.10
fi
