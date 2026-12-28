#!/bin/bash
set -euo pipefail
# release-checksums.sh
# Release に載せる writing-gate の sha256 を release-binaries.sha256 へ書く。
#
# 利用者の手元の prepare-data.sh は、Release から取ったバイナリをこのファイルの sha256 と照合してから使う。
# Go のソースか埋め込みルールを変えたら、同じ PR でこのスクリプトを実行してファイルを更新する。
# CI (release-binaries job) が usadamasa/gh-manage の release-go-binaries action で同じ物を作り、ファイルと突き合わせる。
#
# --check を付けると何も書かずに、ファイルが今のソースと合うかだけを見る。
#
# ビルドの引数と Go の版の決め方は release-go-binaries action の build.sh と同じにする。
# 同じ commit からは、どこで作っても同じ byte 列になる。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
readonly SUMS="$ROOT/release-binaries.sha256"
# tagpr.yaml と ci.yaml が action へ渡す platforms と揃える
readonly PLATFORMS="linux-amd64 linux-arm64 darwin-arm64"

die() {
  printf 'release-checksums: %s\n' "$1" >&2
  exit 1
}

CHECK=false
case "${1:-}" in
  "") ;;
  --check) CHECK=true ;;
  *)
    printf 'usage: release-checksums.sh [--check]\n' >&2
    exit 2
    ;;
esac

sha256() {
  if command -v sha256sum >/dev/null; then
    sha256sum "$@"
  else
    shasum -a 256 "$@"
  fi
}

toolchain=$(go -C "$ROOT" mod edit -json | jq -er '.Toolchain // ("go" + .Go)') || die "go.mod から Go の版を読めません"
[[ "$toolchain" =~ ^go[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "go.mod の Go の版は patch まで書いてください: $toolchain"

WORK_DIR=$(mktemp -d) || die "一時ディレクトリを作成できません"
trap 'rm -rf "$WORK_DIR"' EXIT

names=()
for platform in $PLATFORMS; do
  name="writing-gate-$platform"
  CGO_ENABLED=0 GOOS=${platform%%-*} GOARCH=${platform#*-} GOTOOLCHAIN=$toolchain \
    go build -C "$ROOT" -trimpath -buildvcs=false -ldflags='-s -w -buildid= ' -o "$WORK_DIR/$name" ./writing-gate
  names+=("$name")
done
(cd "$WORK_DIR" && sha256 "${names[@]}") >"$WORK_DIR/sums"

if [ "$CHECK" = true ]; then
  if ! diff -u "$SUMS" "$WORK_DIR/sums"; then
    die "release-binaries.sha256 が今のソースと合いません｡scripts/release-checksums.sh を実行して更新してください"
  fi
  exit 0
fi
cp "$WORK_DIR/sums" "$SUMS"
cat "$SUMS"
