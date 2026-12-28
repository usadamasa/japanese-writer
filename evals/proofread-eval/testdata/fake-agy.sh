#!/bin/bash
set -euo pipefail
# agy CLI の代役｡schema から用途を見分け、JSON の封筒を返す｡FAKE_LOG に呼び出しごとの 1 行を残す｡
schema="" prompt=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --json-schema) schema="$2"; shift ;;
    -p) prompt="$2"; shift ;;
  esac
  shift
done
printf 'agy\n' >>"$FAKE_LOG"

reply() { # STRUCTURED
  jq -nc --argjson s "$1" '{status: "SUCCESS", response: "", structured_output: $s, num_turns: 1, usage: {total_tokens: 100}}'
}

if [[ "$schema" == *changes* ]]; then
  # A と B の出力だけ意味が変わったと答える
  if [[ "$prompt" == *"by-plain"* ]]; then
    reply '{"changes": [{"type": "added", "severity": "light", "original": "x", "revised": "y"}]}'
  else
    reply '{"changes": []}'
  fi
elif [[ "$prompt" == *"本文 2"* ]] || [[ "${prompt%%by-proofread*}" != *"<document_2>"* ]]; then
  # d2 ではいつも 1 番目を、d1 ではいつも proofread を選ぶ
  reply '{"winner": "1", "reason": "r"}'
else
  reply '{"winner": "2", "reason": "r"}'
fi
