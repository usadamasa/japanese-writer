# 利用者の発言を 1 件 1 行で取り出す。入力は transcript 1 本を -n -R で読んだ生の行。
# 書きかけで切れた行があっても 1 本を丸ごと落とさないよう、読めない行だけを飛ばす。
# 文章を扱ったセッション (.md を編集したか、japanese-writer の skill を呼んだ) だけを対象にする。
# 本文は文字列とブロックの配列の両方があるので、配列なら text のブロックだけをつなぐ。

def text_of:
  if type == "string" then .
  else [.[]? | select(.type == "text") | .text] | join("\n")
  end;

def tool_uses: .message.content | arrays | .[] | select(.type == "tool_use");

# user の行のうち、本文のある発言。harness や別のセッションが書いたものもまだ含む
def raw_utterances:
  .[] | select(.type == "user" and (.isMeta | not))
  | select((.origin.kind // "human") == "human" and (.turnOrigin // "human") == "human")
  | select(.isCompactSummary | not)
  | {session_id: .sessionId, timestamp, text: (.message.content | text_of)}
  | select(.text != "");

# origin を持たない古い transcript と、peer の依頼文 (origin が human で届く) を本文の定型で見分ける。
# 依頼文は受領の返し方を冒頭に置くので、先頭の数行だけを見る
def machine_written:
  test("^(<(task-notification|bash-|local-command-|teammate-message)|Another Claude session sent a message:|Here is a note offered by a side agent:|Implement the following plan:|Review this change for security vulnerabilities\\.|Continue the task you were working on\\.|Tool loaded\\.|\\[Request interrupted by user|このメモを渡すため、)")
  or (split("\n")[0:3] | join("\n") | test("着手前に[^\\n]*SendMessage"));

# slash command は名前と引数だけを残し、引数の無いものは落とす
def human_text:
  if test("^<command-") then
    (capture("<command-name>(?<name>[^<]*)</command-name>").name // "") as $name
    | (capture("<command-args>(?<args>[\\s\\S]*?)</command-args>").args // "") as $args
    | if $name != "" and $args != "" then $name + " " + $args else empty end
  elif machine_written then empty
  else .
  end;

def utterances: raw_utterances | (.text | human_text) as $text | .text = $text;

def writes_md:
  any(.[] | tool_uses; (.input.file_path? // "") | endswith(".md"));

# 判定は書き換える前の本文で行う。引数の無い slash command もセッションを対象にする根拠になる
def uses_own_skill:
  any(.[] | tool_uses; .name == "Skill" and ((.input.skill? // "") | startswith("japanese-writer:")))
  or any(raw_utterances; .text | contains("<command-name>/japanese-writer:"));

[inputs | fromjson?]
| if writes_md or uses_own_skill then utterances else empty end
