#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SCRIPT="$ROOT/scripts/apply-patches.sh"
default_prs=$(sed -n '/^      prs:/,/^      push:/s/^        default: "\(.*\)"/\1/p' "$ROOT/.github/workflows/build.yml")
[[ "$default_prs" == '2112 2163 2174 2198 2209 2221 2372 fork#1 fork#3 fork#4 2322 fork#7 fork#6 fork#8 2346 fork#9 fork#10 fork#13 fork#11 fork#12' ]]
out=$("$SCRIPT" v0.4.6 "$default_prs" /tmp --parse-only)
expected=$'upstream 2112\nupstream 2163\nupstream 2174\nupstream 2198\nupstream 2209\nupstream 2221\nupstream 2372\nfork 1\nfork 3\nfork 4\nupstream 2322\nfork 7\nfork 6\nfork 8\nupstream 2346\nfork 9\nfork 10\nfork 13\nfork 11\nfork 12'
[[ "$out" == "$expected" ]]
out=$("$SCRIPT" v0.4.6 '2112 2163 2174 2198 2209 2221 2322' /tmp --parse-only)
upstream_expected=$'upstream 2112\nupstream 2163\nupstream 2174\nupstream 2198\nupstream 2209\nupstream 2221\nupstream 2322'
[[ "$out" == "$upstream_expected" ]]
out=$("$SCRIPT" v0.4.6 '2112 fork#1 2163 fork#3' /tmp --parse-only)
expected=$'upstream 2112\nfork 1\nupstream 2163\nfork 3'
[[ "$out" == "$expected" ]]
if "$SCRIPT" v0.4.6 '2112 fork#0 nope' /tmp --parse-only >/dev/null 2>&1; then exit 1; fi
if "$SCRIPT" v0.4.6 'Tencent#1' /tmp --parse-only >/dev/null 2>&1; then exit 1; fi
echo 'parse tests passed'
