#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SCRIPT="$ROOT/scripts/apply-patches.sh"
out=$("$SCRIPT" v0.4.6 '2112 fork#1 2163 fork#3' /tmp --parse-only)
expected=$'upstream 2112\nfork 1\nupstream 2163\nfork 3'
[[ "$out" == "$expected" ]]
if "$SCRIPT" v0.4.6 '2112 fork#0 nope' /tmp --parse-only >/dev/null 2>&1; then exit 1; fi
if "$SCRIPT" v0.4.6 'Tencent#1' /tmp --parse-only >/dev/null 2>&1; then exit 1; fi
echo 'parse tests passed'
