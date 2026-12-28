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

result() { # COST STRUCTURED
  jq -nc --argjson cost "$1" --argjson s "$2" \
    '{type: "result", subtype: "success", is_error: false, result: "ok", structured_output: $s, total_cost_usd: $cost, num_turns: 3, permission_denials: []}'
}

case "$schema" in
  *changes*)
    # A と B の出力だけ意味が変わったと答える
    if [[ "$prompt" == *"by-plain"* ]]; then
      result 0.01 '{"changes": [{"type": "added", "severity": "light", "original": "x", "revised": "y"}]}'
    else
      result 0.01 '{"changes": []}'
    fi
    ;;
  *winner*)
    # Opus はいつも proofread を選び、Sonnet はいつも 1 番目を選ぶ
    if [[ "$model" == *sonnet* ]] || [[ "${prompt%%by-proofread*}" != *"<document_2>"* ]]; then
      result 0.01 '{"winner": "1"}'
    else
      result 0.01 '{"winner": "2"}'
    fi
    ;;
  *)
    if [ -n "$plugin" ]; then
      printf 'by-proofread\n' >>draft.md
      jq -nc '{type: "user", message: {content: [{type: "tool_result", content: [{type: "text",
        text: "結果です。\n```json\n{\"tier1_applied\": [], \"tier2_proposals\": [{\"category\": \"段落分割\"}], \"tier3_warnings\": []}\n```"}]}]}}'
      result 0.50 null
    else
      printf 'by-plain\n' >>draft.md
      result 0.10 null
    fi
    ;;
esac
