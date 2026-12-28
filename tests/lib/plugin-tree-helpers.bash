# plugin-tree-helpers.bash
# scripts/ を隔離ツリーへ複製して実行するテストの共通ヘルパー
#
# スクリプトは自分の親ディレクトリを plugin root として扱う。実リポジトリや本物の
# ~/.claude/plugins/data を巻き込まないよう、root と data と HOME を WORKDIR 配下へ置く。
#
# macOS では新しく作った実行ファイルの初回の exec に数百 ms かかり、hardlink なら掛からない。
# 実行ファイルは setup_plugin_shared が bats の実行ごとに 1 回だけ作り、各テストへは hardlink で置く。
# 置いた mock を差し替えるときは ln -f で張り直す。上書きで書くと共有の実体を書き換えてしまう。

# スクリプトが使う実コマンド。PATH にはこれらの wrapper だけを載せる。
# go / npx は検出対象のコマンドなので、ホストに同名の実在コマンドがあっても見えてはいけない。
# ディレクトリごと PATH に足すと同居するそれらまで見えてしまうので、個別に持ち込む
PLUGIN_TREE_COMMANDS=(
  basename
  cat
  chmod
  cksum
  cmp
  cp
  dirname
  find
  grep
  jq
  ln
  mkdir
  mktemp
  mv
  rm
  sha256sum
  shasum
  sort
  touch
  tr
  uname
  wc
  xargs
)

# setup_plugin_shared -> PATH に載せる実コマンドの wrapper と mock の実体を作る。setup_file から呼ぶ。
# mock は実行時に WORKDIR と SHARED_TMPL を環境変数から読む
setup_plugin_shared() {
  SHARED_WRAP="$BATS_RUN_TMPDIR/plugin-shared/wrap"
  SHARED_TMPL="$BATS_RUN_TMPDIR/plugin-shared/tmpl"
  export SHARED_WRAP SHARED_TMPL
  # 先に読み込んだテストファイルが作っていれば、それを使う
  [ -d "$SHARED_TMPL" ] && return 0
  mkdir -p "$SHARED_WRAP" "$SHARED_TMPL"

  # shim 経由のコマンドは元の PATH が無いと本体を探せないことがあるため、
  # symlink ではなく元の PATH で起動する wrapper にする
  local cmd quoted_path
  quoted_path=$(printf '%q' "$PATH")
  for cmd in "${PLUGIN_TREE_COMMANDS[@]}"; do
    command -v "$cmd" >/dev/null || continue
    cat >"$SHARED_WRAP/$cmd" <<EOF
#!/bin/bash
PATH=$quoted_path exec $cmd "\$@"
EOF
    chmod +x "$SHARED_WRAP/$cmd"
  done

  cat >"$SHARED_TMPL/noop" <<'EOF'
#!/bin/bash
exit 0
EOF

  # scan の結果として errors=N の固定 JSON を返す偽の writing-gate
  local errors
  for errors in 0 1; do
    cat >"$SHARED_TMPL/fake-gate-$errors" <<EOF
#!/bin/bash
echo '{"errors":$errors,"warnings":0,"findings":[]}'
EOF
  done

  # `go build -C ROOT -o OUT ./...` を受け、OUT/writing-gate に $WORKDIR/go-errors の件数を返す
  # 偽バイナリを置く。OUT が相対なら ROOT から解決する。
  # 呼び出しは go.log に、受け取った GOTOOLCHAIN (未設定なら <unset>) は go-env.log に記録する。
  # writing-gate を hardlink にすると、2 回目のビルドで prepare-data.sh の mv が同じ実体どうしになって失敗する
  cat >"$SHARED_TMPL/go" <<'EOF'
#!/bin/bash
echo "$*" >>"$WORKDIR/go.log"
echo "${GOTOOLCHAIN-<unset>}" >>"$WORKDIR/go-env.log"
root=""; out=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    -C) root="$2"; shift 2 ;;
    -o) out="$2"; shift 2 ;;
    *) shift ;;
  esac
done
case "$out" in /*) ;; *) out="$root/$out" ;; esac
mkdir -p "$out"
ln -s "$SHARED_TMPL/fake-gate-$(cat "$WORKDIR/go-errors")" "$out/writing-gate"
EOF

  # $WORKDIR/go-fail-msg を stderr へ出して失敗する go
  cat >"$SHARED_TMPL/go-fail" <<'EOF'
#!/bin/bash
cat "$WORKDIR/go-fail-msg" >&2
exit 1
EOF

  # `curl ... --output DEST URL` を受け、URL を curl.log に記録して $WORKDIR/curl-body を DEST へ写す。
  # $WORKDIR/curl-fail があれば、その中身を stderr へ出して失敗する
  cat >"$SHARED_TMPL/curl" <<'EOF'
#!/bin/bash
dest=""; url=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --output) dest="$2"; shift 2 ;;
    --proto | --proto-redir | --connect-timeout | --max-time) shift 2 ;;
    -*) shift ;;
    *) url="$1"; shift ;;
  esac
done
echo "$url" >>"$WORKDIR/curl.log"
if [ -f "$WORKDIR/curl-fail" ]; then
  cat "$WORKDIR/curl-fail" >&2
  exit 22
fi
cat "$WORKDIR/curl-body" >"$dest"
EOF

  chmod +x "$SHARED_TMPL"/*
}

# mock_release [BODY] -> plugin の版の Release に BODY (既定は errors=1 を返す偽の writing-gate) が載っている状態を作る。
# plugin.json と、BODY の sha256 を全 platform の名前で並べた release-binaries.sha256 を plugin root に置き、curl の mock を置く
mock_release() {
  local -r body="${1:-$SHARED_TMPL/fake-gate-1}"
  local sum platform
  mkdir -p "$ROOT/.claude-plugin"
  printf '{"version":"2026.0102.3"}\n' >"$ROOT/.claude-plugin/plugin.json"
  cp "$body" "$WORKDIR/curl-body"
  if command -v sha256sum >/dev/null; then
    sum=$(sha256sum "$body")
  else
    sum=$(shasum -a 256 "$body")
  fi
  for platform in linux-amd64 linux-arm64 darwin-amd64 darwin-arm64; do
    printf '%s  writing-gate-%s\n' "${sum%% *}" "$platform"
  done >"$ROOT/release-binaries.sha256"
  ln -f "$SHARED_TMPL/curl" "$MOCK_PATH/curl"
}

# curl_calls -> curl が呼ばれた回数
curl_calls() {
  if [ -f "$WORKDIR/curl.log" ]; then
    wc -l <"$WORKDIR/curl.log" | tr -d ' '
  else
    printf '0\n'
  fi
}

# setup_plugin_tree -> WORKDIR / ROOT / DATA / HOME / MOCK_PATH を用意して export する。
# go の入力として go.mod と *.go と rules.json を複製する (stamp の計算対象)
setup_plugin_tree() {
  WORKDIR=$(mktemp -d "${TMPDIR:-/tmp}/plugin-test.XXXXXX")
  # TMPDIR が / で終わると // を含むパスになる。スクリプトは cd && pwd で正規化した
  # パスを出すので、比べる側も揃えておく
  WORKDIR=$(cd "$WORKDIR" && pwd)
  export WORKDIR
  SRC="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
  ROOT="$WORKDIR/plugin"
  mkdir -p "$ROOT/writing-gate/internal/rules"
  cp -R "$SRC/scripts" "$ROOT/scripts"
  cp -R "$SRC/hooks" "$ROOT/hooks"
  cp "$SRC/go.mod" "$ROOT/go.mod"
  cp "$SRC/writing-gate/main.go" "$ROOT/writing-gate/main.go"
  cp "$SRC/writing-gate/internal/rules/rules.json" "$ROOT/writing-gate/internal/rules/rules.json"

  CLAUDE_PLUGIN_DATA="$WORKDIR/data"
  export CLAUDE_PLUGIN_DATA
  DATA="$CLAUDE_PLUGIN_DATA"
  export DATA

  HOME="$WORKDIR/home"
  mkdir -p "$HOME"
  export HOME

  # mock (go / npx) はテストごとの MOCK_PATH に置き、テストが消したり差し替えたりする
  MOCK_PATH="$WORKDIR/mockbin"
  mkdir -p "$MOCK_PATH"
  PATH="$MOCK_PATH:$SHARED_WRAP"
  export PATH
}

teardown_plugin_tree() {
  chmod -R u+w "$WORKDIR"
  rm -rf "$WORKDIR"
}

# mock_cmd NAME -> 何もしない実行ファイルを PATH に置く
mock_cmd() {
  ln -f "$SHARED_TMPL/noop" "$MOCK_PATH/$1"
}

# mock_go [ERRORS] -> scan の結果として errors=ERRORS (既定 1) を返す writing-gate をビルドする go を置く
mock_go() {
  printf '%s\n' "${1:-1}" >"$WORKDIR/go-errors"
  ln -f "$SHARED_TMPL/go" "$MOCK_PATH/go"
}

# mock_go_fail MESSAGE -> MESSAGE を stderr へ出して失敗する go を置く
mock_go_fail() {
  printf '%s\n' "$1" >"$WORKDIR/go-fail-msg"
  ln -f "$SHARED_TMPL/go-fail" "$MOCK_PATH/go"
}

# go_calls -> go が呼ばれた回数
go_calls() {
  if [ -f "$WORKDIR/go.log" ]; then
    wc -l <"$WORKDIR/go.log" | tr -d ' '
  else
    printf '0\n'
  fi
}
