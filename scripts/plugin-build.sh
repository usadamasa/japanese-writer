#!/bin/bash
# plugin-build.sh
# japanese-writer の成果物をすべて ${CLAUDE_PLUGIN_DATA} へ建てる、plugin 共通の名前のビルドの入口。
# --if-stale は前回のバイナリが残っていると go が無くても 0 で終わるので、付けずに呼ぶ。
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
readonly SCRIPT_DIR

"$SCRIPT_DIR/prepare-data.sh"
