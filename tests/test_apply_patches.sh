#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SCRIPT="$ROOT/scripts/apply-patches.sh"
default_prs=$(sed -n '/^      prs:/,/^      push:/s/^        default: "\(.*\)"/\1/p' "$ROOT/.github/workflows/build.yml")
[[ "$default_prs" == '2112 2163 2174 2198 2209 2221 2372 fork#1 fork#3 fork#4 2322 fork#7 fork#6 fork#8 2346 fork#9 fork#10 fork#11 1521' ]]
out=$("$SCRIPT" v0.4.6 "$default_prs" /tmp --parse-only)
expected=$'upstream 2112\nupstream 2163\nupstream 2174\nupstream 2198\nupstream 2209\nupstream 2221\nupstream 2372\nfork 1\nfork 3\nfork 4\nupstream 2322\nfork 7\nfork 6\nfork 8\nupstream 2346\nfork 9\nfork 10\nfork 11\nupstream 1521'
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

# A closed/unmerged PR may still be intentionally carried by a pinned patch.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/patches/v0.4.6"
git -C "$tmp" init -q
git -C "$tmp" config user.email test@example.invalid
git -C "$tmp" config user.name test
echo base > "$tmp/file"
git -C "$tmp" add file && git -C "$tmp" commit -qm base
echo changed > "$tmp/file"
git -C "$tmp" diff > "$tmp/patches/v0.4.6/2163.patch"
git -C "$tmp" checkout -q -- file
cat > "$tmp/bin/gh" <<'GH'
#!/usr/bin/env bash
printf '{"merged":false,"state":"closed"}\n'
GH
chmod +x "$tmp/bin/gh"
(cd "$tmp" && PATH="$tmp/bin:$PATH" "$SCRIPT" v0.4.6 2163 "$tmp/patches") >/dev/null
[[ $(cat "$tmp/file") == changed ]]
if (cd "$tmp" && PATH="$tmp/bin:$PATH" "$SCRIPT" v0.4.6 999 "$tmp/patches") >/dev/null 2>&1; then exit 1; fi
echo 'closed pinned/unpinned tests passed'
