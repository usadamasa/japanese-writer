#!/bin/bash
set -euo pipefail
# claude CLI の代役｡引数から用途を見分け、stream-json を返す｡FAKE_LOG に呼び出しごとの引数を残す｡
plugin="" schema="" model=""
printf '%s\n' "$*" >>"$FAKE_LOG"
while [ "$#" -gt 0 ]; do
  case "$1" in
    --plugin-dir) plugin="$2"; shift ;;
    --json-schema) schema="$2"; shift ;;
    --model) model="$2"; shift ;;
  esac
  shift
done
prompt=$(cat)

plugins='[]'
if [ -n "$plugin" ]; then
  plugins=$(jq -nc --arg p "$plugin" '[{name: "japanese-writer", path: $p}]')
fi
jq -nc --argjson p "$plugins" '{type: "system", subtype: "init", plugins: $p}'

jq -nc --arg m "${FAKE_MODEL:-$model}" '{type: "assistant", message: {model: $m, content: []}}'

result() { # COST [STRUCTURED]
  jq -nc --argjson cost "$1" --argjson s "${2:-null}" \
    '{type: "result", subtype: "success", is_error: false, result: "ok", structured_output: $s, total_cost_usd: $cost, num_turns: 3, permission_denials: []}'
}

if [[ "$schema" == *changes* ]]; then
  # A と B の出力だけ意味が変わったと答える
  if [[ "$prompt" == *"by-plain"* ]]; then
    result 0.01 '{"changes": [{"type": "added", "severity": "light", "original": "x", "revised": "y"}]}'
  else
    result 0.01 '{"changes": []}'
  fi
elif [[ "$schema" == *winner* ]]; then
  # d2 ではいつも 1 番目を、d1 ではいつも proofread を選ぶ
  if [[ "$prompt" == *"本文 2"* ]] || [[ "${prompt%%by-proofread*}" != *"<document_2>"* ]]; then
    result 0.01 '{"winner": "1", "reason": "r"}'
  else
    result 0.01 '{"winner": "2", "reason": "r"}'
  fi
elif [ -n "$plugin" ]; then
  printf 'by-proofread\n' >>draft.md
  jq -nc '{type: "user", message: {content: [{type: "tool_result", content: [{type: "text",
    text: "結果です。\n```json\n{\"tier1_applied\": [], \"tier2_proposals\": [{\"category\": \"段落分割\"}], \"tier3_warnings\": []}\n```"}]}]}}'
  result 0.50
else
  printf 'by-plain\n' >>draft.md
  result 0.10
fi
