#!/bin/bash
set -euo pipefail
# prepare-data.sh
# plugin の data ディレクトリ (${CLAUDE_PLUGIN_DATA}) に、hook と skill が使うものを用意する。
#
#   1. textlint-run.sh を data の bin/ へ複製する
#   2. writing-gate を一時ディレクトリへ用意し、検証してから data の bin/ へ置く。
#      plugin の版の Release にビルド済みのバイナリがあり、plugin と一緒に配る release-binaries.sha256 と
#      sha256 が合えば、それを使う。取れない・合わないときは go でビルドする
#
# textlint-run.sh を plugin の bin/ に置かないのは、claude.ai が bin/ にファイルを持つ plugin を
# 受け付けないため。skill は data の bin/ の固定パスで呼び、sandbox の excludedCommands にもそのパスで載せる。
#
# plugin root (${CLAUDE_PLUGIN_ROOT}) は版ごとに別のディレクトリになり、update のたびに
# 中身が入れ替わる。data は update をまたいで残るので、ここへ置けば張り直しが要らない。
#
# --if-stale を付けると、ビルドの入力 (Go のソースと埋め込みルール) の cksum が前回と同じで
# バイナリが残っていればビルドを省く。SessionStart hook はこちらで呼ぶ。
# 入力の中身で判定するので、版の文字列を上げ忘れたローカルの変更でもビルドし直す。
#
# --check を付けると何も書かずに点検だけする。--if-stale がビルドを省く状態で、置かれた
# バイナリが検証に通り、textlint-run.sh の複製が今の版と同じなら 0、欠けがあれば項目を挙げて 1 を返す。
# sandbox の中から準備済みかを確かめるのに使う。
#
# 検証は exit 0 だけでは足りない。ルールは go:embed でバイナリへ焼き込まれるので、古い
# バイナリでも scan は成功する。既知の process-leak パターンが error として出ることまで見る。
# 検証に通るまで data の bin/ には触れないので、失敗しても前回のバイナリが残る。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# rules.json の process-leak にある逐語パターン。検証用の probe に埋める
LEAK_PROBE='ご要望に従い、この節を書き直しました｡'

usage() {
  printf 'usage: prepare-data.sh [--if-stale | --check]\n' >&2
  printf '  --if-stale  ビルドの入力が前回と同じで、バイナリが残っていればビルドしない\n' >&2
  printf '  --check     何も書かずに、準備が済んでいるかだけを点検する\n' >&2
}

say() {
  printf 'prepare-data: %s\n' "$1"
}

die() {
  printf 'prepare-data: %s\n' "$1" >&2
  exit 1
}

IF_STALE=false
CHECK=false
while [ "$#" -gt 0 ]; do
  case "$1" in
    --if-stale)
      IF_STALE=true
      shift
      ;;
    --check)
      CHECK=true
      shift
      ;;
    --help | -h)
      usage
      exit 0
      ;;
    *)
      usage
      die "不明なオプション: $1"
      ;;
  esac
done

DATA="${CLAUDE_PLUGIN_DATA:-}"
[ -n "$DATA" ] || die "CLAUDE_PLUGIN_DATA が設定されていません (plugin の data ディレクトリを渡してください)"
case "$DATA" in
  /*) ;;
  *) die "CLAUDE_PLUGIN_DATA は絶対パスで渡してください: $DATA" ;;
esac

BIN_DIR="$DATA/bin"
GATE="$BIN_DIR/writing-gate"
STAMP="$BIN_DIR/.inputs.cksum"
TEXTLINT_SRC="$ROOT/scripts/textlint-run.sh"
TEXTLINT_DST="$BIN_DIR/textlint-run.sh"

# input_cksum -> ビルドの入力の cksum を 1 行で返す。パスは root からの相対にして、
# 版ごとに置き場が変わっても中身が同じなら同じ値にする
input_cksum() {
  (
    cd "$ROOT"
    find . \( -path ./tmp -o -path ./bin -o -path ./.git \) -prune -o -type f \
      \( -name '*.go' -o -name go.mod -o -name go.sum -o -name rules.json \) -print0 |
      LC_ALL=C sort -z |
      xargs -0 cksum
  ) | cksum
}

# verify_gate BIN -> BIN が既知の process-leak パターンを error として拾えば、その件数を出して 0 を返す。
# 拾えなければ理由を stderr へ出して 1 を返す。probe はプロセス置換で渡し、ファイルを書かない
verify_gate() {
  local bin="$1" scan_out parse_err errors
  if ! scan_out=$("$bin" scan --format json <(printf '# probe\n\n%s\n' "$LEAK_PROBE") 2>&1); then
    printf '%s\n' "$scan_out" >&2
    printf 'prepare-data: writing-gate の実行に失敗しました: %s\n' "$bin" >&2
    return 1
  fi
  if ! parse_err=$(printf '%s' "$scan_out" | jq empty 2>&1); then
    printf '%s\n' "$scan_out" >&2
    printf 'prepare-data: writing-gate scan の出力が JSON ではありません: %s\n' "$parse_err" >&2
    return 1
  fi
  errors=$(printf '%s' "$scan_out" | jq '.errors // 0')
  if [ "$errors" -lt 1 ]; then
    printf 'prepare-data: writing-gate が既知の process-leak パターンを拾いません (errors=%s)｡埋め込みルールが壊れています: %s\n' \
      "$errors" "$bin" >&2
    return 1
  fi
  printf '%s\n' "$errors"
}

textlint_is_current() {
  [ -x "$TEXTLINT_DST" ] && cmp -s "$TEXTLINT_SRC" "$TEXTLINT_DST"
}

# ---------------------------------------------------------------------------
# --check: 何も書かずに点検する
# ---------------------------------------------------------------------------
if [ "$CHECK" = true ]; then
  command -v jq >/dev/null || die "jq が見つかりません (writing-gate の検証に使います)"
  if ! inputs=$(input_cksum); then
    die "ビルドの入力の cksum を計算できません: $ROOT"
  fi
  gaps=()
  if [ ! -x "$GATE" ]; then
    gaps+=("writing-gate がありません: $GATE")
  else
    if [ ! -f "$STAMP" ] || [ "$(cat "$STAMP")" != "$inputs" ]; then
      gaps+=("ビルドの入力 (Go のソースと埋め込みルール) が前回のビルドと違います: $GATE")
    fi
    if ! verify_gate "$GATE" >/dev/null; then
      gaps+=("置かれた writing-gate が検証に通りません (process-leak を拾わない): $GATE")
    fi
  fi
  if ! textlint_is_current; then
    gaps+=("data の textlint-run.sh が今の版と違います: $TEXTLINT_DST")
  fi
  if [ "${#gaps[@]}" -gt 0 ]; then
    for gap in "${gaps[@]}"; do
      printf 'prepare-data: 欠け: %s\n' "$gap" >&2
    done
    exit 1
  fi
  say "点検 ok: writing-gate と textlint-run.sh は準備済みです: $GATE"
  exit 0
fi

# ---------------------------------------------------------------------------
# 1. textlint-run.sh
# ---------------------------------------------------------------------------
place_textlint() {
  # 実行中の textlint-run.sh を途中で書き換えないよう、隣へ書いてから置き換える。
  # 同時に動くビルドと取り合わないよう、名前に PID を入れる
  local -r tmp="$TEXTLINT_DST.tmp.$$"
  mkdir -p "$BIN_DIR" || die "ディレクトリを作成できません: $BIN_DIR"
  cp "$TEXTLINT_SRC" "$tmp" || die "textlint-run.sh を複製できません: $TEXTLINT_DST"
  chmod +x "$tmp" || die "textlint-run.sh に実行権限を付けられません: $TEXTLINT_DST"
  mv -f "$tmp" "$TEXTLINT_DST" || die "textlint-run.sh を置き換えられません: $TEXTLINT_DST"
  say "textlint-run.sh を更新しました: $TEXTLINT_DST"
}

textlint_is_current || place_textlint

# ---------------------------------------------------------------------------
# 2. writing-gate
# ---------------------------------------------------------------------------
if ! inputs=$(input_cksum); then
  die "ビルドの入力の cksum を計算できません: $ROOT"
fi

if [ "$IF_STALE" = true ] && [ -x "$GATE" ] && [ -f "$STAMP" ] && [ "$(cat "$STAMP")" = "$inputs" ]; then
  exit 0
fi

command -v jq >/dev/null || die "jq が見つかりません (writing-gate の検証に使います)"

mkdir -p "$BIN_DIR" "$DATA/tmp" || die "ディレクトリを作成できません: $DATA"
WORK_DIR=$(mktemp -d "$DATA/tmp/build-XXXXXX") || die "一時ディレクトリを作成できません: $DATA/tmp"
trap 'rm -rf "$WORK_DIR"' EXIT

# release_platform -> Release のバイナリの名前に付く <GOOS>-<GOARCH> を返す。配っていない組み合わせなら 1 を返す
release_platform() {
  local os arch
  os=$(uname -s) || return 1
  arch=$(uname -m) || return 1
  case "$os" in
    Linux) os=linux ;;
    Darwin) os=darwin ;;
    *) return 1 ;;
  esac
  case "$arch" in
    x86_64 | amd64) arch=amd64 ;;
    arm64 | aarch64) arch=arm64 ;;
    *) return 1 ;;
  esac
  printf '%s-%s\n' "$os" "$arch"
}

# sha256_of FILE -> FILE の sha256 を返す
sha256_of() {
  local out
  if command -v sha256sum >/dev/null; then
    out=$(sha256sum "$1") || return 1
  elif command -v shasum >/dev/null; then
    out=$(shasum -a 256 "$1") || return 1
  else
    return 1
  fi
  printf '%s\n' "${out%% *}"
}

# fetch_release_gate DEST -> plugin の版の Release から writing-gate を DEST へ取り、release-binaries.sha256 と
# 合えば 0 を返す。使えなければ理由を stderr へ 1 行出して 1 を返し、DEST を残さない (呼び手は go でビルドする)。
# 照合の基準は plugin と一緒に配るファイルなので、Release の物が書き換えられていれば合わない。
# Release より後にソースが変わった版でも合わない (CI が release-binaries.sha256 をソースに揃えさせる)。
fetch_release_gate() {
  local -r dest="$1" sums="$ROOT/release-binaries.sha256"
  local platform version expected="" sum name actual
  [ -f "$sums" ] || return 1
  command -v curl >/dev/null || return 1
  platform=$(release_platform) || return 1
  version=$(jq -er '.version' "$ROOT/.claude-plugin/plugin.json") || return 1
  [[ "$version" =~ ^[0-9]+(\.[0-9]+)*$ ]] || return 1
  while read -r sum name; do
    if [ "$name" = "writing-gate-$platform" ]; then
      expected="$sum"
    fi
  done <"$sums"
  [ -n "$expected" ] || return 1

  local -r url="$RELEASE_BASE_URL/$version/writing-gate-$platform"
  # 取れない環境で SessionStart を待たせないよう、接続と全体の時間を短く切る
  if ! curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
    --connect-timeout 5 --max-time 30 --output "$dest" "$url" 2>"$WORK_DIR/curl.err"; then
    printf 'prepare-data: Release から writing-gate を取れませんでした (%s): %s\n' \
      "$url" "$(tr '\n' ' ' <"$WORK_DIR/curl.err")" >&2
    rm -f "$dest"
    return 1
  fi
  if ! actual=$(sha256_of "$dest") || [ "$actual" != "$expected" ]; then
    printf 'prepare-data: Release の writing-gate の sha256 が release-binaries.sha256 と合いません (%s)\n' "$url" >&2
    rm -f "$dest"
    return 1
  fi
  chmod +x "$dest" || {
    rm -f "$dest"
    return 1
  }
}

readonly RELEASE_BASE_URL="https://github.com/usadamasa/japanese-writer/releases/download"

if fetch_release_gate "$WORK_DIR/writing-gate"; then
  say "Release のビルド済みの writing-gate を使います: $GATE"
else
  command -v go >/dev/null || die "go が見つかりません (Release のビルド済みの writing-gate を使えないとき、ビルドに使います)"
  # 起動したリポジトリの devShell が付けた GOTOOLCHAIN=local は、そのリポジトリの方針なので受け継がない。
  # PATH の go が go.mod より古ければ go が toolchain を取りに行く。hook は sandbox の外で動くので取得できる。
  # 置き場は sandbox から書けないので、建て直しは利用者が `!` を前置して setup.sh を実行する。
  say "writing-gate をビルドします: $GATE"
  if ! GOTOOLCHAIN=auto go build -C "$ROOT" -o "$WORK_DIR/" ./...; then
    printf 'prepare-data: go build に失敗しました｡原因は上の go の出力にあります (toolchain を取れなかったなど)\n' >&2
    printf 'prepare-data: 原因を取り除いたら、セッションを開き直さずに次のコマンドを Claude Code のプロンプトで実行すると建て直せます:\n' >&2
    printf '  ! CLAUDE_PLUGIN_DATA="%s" "%s"\n' "$DATA" "$ROOT/scripts/setup.sh" >&2
    exit 1
  fi
  [ -x "$WORK_DIR/writing-gate" ] || die "ビルドは成功しましたが writing-gate がありません"
fi

if ! errors=$(verify_gate "$WORK_DIR/writing-gate"); then
  die "用意した writing-gate の検証に失敗しました｡data の bin/ は前回のまま残します"
fi

# 前のバージョンの plugin のビルドが同時に動いていると、置いた直後に古い成果物で上書きされることがある。
# ほかのビルドを待つとセッションの開始が遅れるので、lock は取らずに、置いた結果を確かめて置き直す
readonly PLACE_ATTEMPTS=3
for ((i = 0; i < PLACE_ATTEMPTS; i++)); do
  cp "$WORK_DIR/writing-gate" "$WORK_DIR/placing" || die "writing-gate を複製できません: $WORK_DIR"
  mv -f "$WORK_DIR/placing" "$GATE" || die "writing-gate を置き換えられません: $GATE"
  textlint_is_current || place_textlint
  if cmp -s "$WORK_DIR/writing-gate" "$GATE" && textlint_is_current; then
    # stamp は再ビルドの判定にだけ使う。古いバイナリに新しい stamp が付くと次の --if-stale が
    # ビルドを省くので、バイナリを確かめてから書く。逆の組み合わせは、ビルドし直すだけで害はない
    printf '%s\n' "$inputs" >"$STAMP" || die "stamp を書けません: $STAMP"
    # 比較と stamp の書き込みの間にほかのビルドがバイナリを置くと、古いバイナリに今の stamp が付く。
    # stamp を書いた後にもう 1 回比べ、違っていたら stamp を消して置き直す
    if cmp -s "$WORK_DIR/writing-gate" "$GATE"; then
      say "検証 ok: process-leak を検出しました (errors=$errors): $GATE"
      exit 0
    fi
    rm -f "$STAMP" || die "stamp を消せません: $STAMP"
  fi
done
# ここへ来るのは最後の比較が合わなかったときで、stamp は残っていてもほかのビルドのもの。
# 消しておけば、どちらのバイナリが残っていても次の --if-stale が建て直す
rm -f "$STAMP" || die "stamp を消せません: $STAMP"
die "ほかのビルドに上書きされ続けて、今のバージョンの成果物を置けませんでした: $BIN_DIR"
