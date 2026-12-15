#!/usr/bin/env bats
# writing-retrospective が同梱する利用者の発言の抽出フィルタのテスト
bats_require_minimum_version 1.5.0

REPO_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
FILTER="$REPO_ROOT/skills/writing-retrospective/extract-user-utterances.jq"

setup() {
  USER_SAYS='{"type":"user","sessionId":"s1","timestamp":"2026-11-01T00:00:00Z","message":{"role":"user","content":"結論を先に書いて"}}'
  USER_BLOCKS='{"type":"user","sessionId":"s1","timestamp":"2026-11-01T00:01:00Z","message":{"role":"user","content":[{"type":"text","text":"その節は要らない"}]}}'
  TOOL_RESULT='{"type":"user","sessionId":"s1","timestamp":"2026-11-01T00:02:00Z","message":{"role":"user","content":[{"type":"tool_result","content":"ok"}]}}'
  META='{"type":"user","isMeta":true,"sessionId":"s1","timestamp":"2026-11-01T00:03:00Z","message":{"role":"user","content":"skill の本文"}}'
  EDIT_MD='{"type":"assistant","sessionId":"s1","message":{"content":[{"type":"tool_use","name":"Edit","input":{"file_path":"/x/docs/a.md","old_string":"a","new_string":"b"}}]}}'
  EDIT_GO='{"type":"assistant","sessionId":"s1","message":{"content":[{"type":"tool_use","name":"Edit","input":{"file_path":"/x/main.go","old_string":"a","new_string":"b"}}]}}'
  SKILL_OWN='{"type":"assistant","sessionId":"s1","message":{"content":[{"type":"tool_use","name":"Skill","input":{"skill":"japanese-writer:proofread"}}]}}'
  SKILL_OTHER='{"type":"assistant","sessionId":"s1","message":{"content":[{"type":"tool_use","name":"Skill","input":{"skill":"other-plugin:writer"}}]}}'
}

# transcript の行を引数で受け、SKILL.md と同じ呼び出しでフィルタに通す
extract() {
  printf '%s\n' "$@" | jq -n -R -c -f "$FILTER"
}

# 本文が文字列の user エントリを作る
user_says() {
  jq -n -c --arg text "$1" '{type: "user", sessionId: "s1", timestamp: "2026-11-01T00:05:00Z", message: {role: "user", content: $text}}'
}

@test ".md を編集したセッションから利用者の発言を取り出す" {
  run -0 extract "$USER_SAYS" "$EDIT_MD"
  [ "$(jq -r '.session_id' <<< "$output")" = "s1" ]
  [ "$(jq -r '.timestamp' <<< "$output")" = "2026-11-01T00:00:00Z" ]
  [ "$(jq -r '.text' <<< "$output")" = "結論を先に書いて" ]
}

@test "本文がブロックの配列なら text のブロックを取り出す" {
  run -0 extract "$USER_BLOCKS" "$EDIT_MD"
  [ "$(jq -r '.text' <<< "$output")" = "その節は要らない" ]
}

@test "tool_result と isMeta の user エントリは発言に数えない" {
  run -0 extract "$USER_SAYS" "$TOOL_RESULT" "$META" "$EDIT_MD"
  [ "$(wc -l <<< "$output" | tr -d ' ')" = "1" ]
  [ "$(jq -r '.text' <<< "$output")" = "結論を先に書いて" ]
}

@test "japanese-writer の skill を Skill ツールで呼んだセッションも対象にする" {
  run -0 extract "$USER_SAYS" "$SKILL_OWN"
  [ "$(jq -r '.text' <<< "$output")" = "結論を先に書いて" ]
}

@test "利用者が japanese-writer の slash command を入力したセッションも対象にする" {
  command='{"type":"user","sessionId":"s1","timestamp":"2026-11-01T00:04:00Z","message":{"role":"user","content":"<command-name>/japanese-writer:proofread</command-name>"}}'
  run -0 extract "$USER_SAYS" "$command"
  [ "$(jq -sr 'map(.text) | first' <<< "$output")" = "結論を先に書いて" ]
}

@test ".md を編集せず japanese-writer の skill も呼んでいないセッションは何も出さない" {
  run -0 extract "$USER_SAYS" "$EDIT_GO" "$SKILL_OTHER"
  [ -z "$output" ]
}

@test "壊れた行があっても、その前後の行から発言を取り出す" {
  run -0 extract "$USER_SAYS" '{"type":"user","sessionId":"s1","mess' "$USER_BLOCKS" "$EDIT_MD"
  [ "$(jq -sr 'map(.text) | join(",")' <<< "$output")" = "結論を先に書いて,その節は要らない" ]
}

@test "origin か turnOrigin が human 以外の発言と compact の要約は出さない" {
  notification='{"type":"user","origin":{"kind":"task-notification"},"sessionId":"s1","timestamp":"2026-11-01T00:06:00Z","message":{"role":"user","content":"<task-notification>\n<task-id>b1</task-id>\n</task-notification>"}}'
  scheduled='{"type":"user","turnOrigin":"scheduled","sessionId":"s1","timestamp":"2026-11-01T00:06:30Z","message":{"role":"user","content":"<command-name>/activity-watcher</command-name>\n<command-args>tick</command-args>"}}'
  peer='{"type":"user","origin":{"kind":"peer"},"promptSource":"system","sessionId":"s1","timestamp":"2026-11-01T00:07:00Z","message":{"role":"user","content":"その節を消して"}}'
  summary='{"type":"user","isCompactSummary":true,"sessionId":"s1","timestamp":"2026-11-01T00:08:00Z","message":{"role":"user","content":"This session is being continued from a previous conversation"}}'
  human='{"type":"user","origin":{"kind":"human"},"sessionId":"s1","timestamp":"2026-11-01T00:09:00Z","message":{"role":"user","content":"見出しを短くして"}}'
  run -0 extract "$notification" "$scheduled" "$peer" "$summary" "$human" "$EDIT_MD"
  [ "$(jq -sr 'map(.text) | join(",")' <<< "$output")" = "見出しを短くして" ]
}

@test "harness や別のセッションが書いた定型の本文は出さない" {
  interrupted='{"type":"user","sessionId":"s1","timestamp":"2026-11-01T00:10:00Z","message":{"role":"user","content":[{"type":"text","text":"[Request interrupted by user for tool use]"}]}}'
  run -0 extract "$USER_SAYS" "$EDIT_MD" "$interrupted" \
    "$(user_says $'Another Claude session sent a message:\nその節を消して')" \
    "$(user_says $'Here is a note offered by a side agent:\n見出しを短くして')" \
    "$(user_says $'Implement the following plan:\n\n# 計画')" \
    "$(user_says $'Review this change for security vulnerabilities.\n\nChanged files:')" \
    "$(user_says 'Continue the task you were working on.')" \
    "$(user_says 'Tool loaded.')" \
    "$(user_says 'このメモを渡すため、x (/x) で新しいセッションとして起こしました。')" \
    "$(user_says $'# 依頼: 節を足す\n\n着手前に、`SendMessage` で `x-1` へ受領を 1 行返してください。')" \
    "$(user_says '<task-notification><task-id>b1</task-id></task-notification>')" \
    "$(user_says '<bash-stdout>ok</bash-stdout><bash-stderr></bash-stderr>')" \
    "$(user_says '<local-command-stdout>done</local-command-stdout>')" \
    "$(user_says '<teammate-message teammate_id="t1">done</teammate-message>')"
  [ "$(jq -sr 'map(.text) | join(",")' <<< "$output")" = "結論を先に書いて" ]
}

@test "slash command は名前と引数だけを残し、引数の無いものは出さない" {
  with_args="$(user_says $'<command-message>japanese-writer:proofread</command-message>\n<command-name>/japanese-writer:proofread</command-name>\n<command-args>docs/a.md の結論を先に</command-args>')"
  without_args="$(user_says $'<command-message>crit:crit</command-message>\n<command-name>/crit</command-name>')"
  run -0 extract "$with_args" "$without_args"
  [ "$(jq -sr 'map(.text) | join(",")' <<< "$output")" = "/japanese-writer:proofread docs/a.md の結論を先に" ]
}

@test "画像の参照や貼り付けで始まる発言は利用者の発言として残す" {
  image='{"type":"user","sessionId":"s1","timestamp":"2026-11-01T00:11:00Z","message":{"role":"user","content":[{"type":"text","text":"[Image #1] 黒字は見にくい"}]}}'
  pasted="$(user_says $'\n\n<pasted_content>本文</pasted_content>\nこの段落を削って')"
  pasted_first="$(user_says $'<pasted_content id="1">\n本文\n</pasted_content id="1">\n\n この節を見て')"
  run -0 extract "$image" "$pasted" "$pasted_first" "$EDIT_MD"
  [ "$(wc -l <<< "$output" | tr -d ' ')" = "3" ]
}
