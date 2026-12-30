#!/usr/bin/env bash
# Replay the complete pinned default chain in an isolated clean checkout.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SOURCE=${1:?usage: test_pinned_chain.sh SOURCE_REPO [BASE_REF]}
BASE=${2:-v0.4.6}
PRS=$(sed -n '/^      prs:/,/^      push:/s/^        default: "\(.*\)"/\1/p' "$ROOT/.github/workflows/build.yml")
TEMP=$(mktemp -d)
cleanup() {
  git -C "$SOURCE" worktree remove --force "$TEMP/source" >/dev/null 2>&1 || true
  rmdir "$TEMP" 2>/dev/null || true
}
trap cleanup EXIT
git -C "$SOURCE" worktree add --detach "$TEMP/source" "$BASE" >/dev/null
while read -r kind number; do
  patch="$ROOT/patches/v0.4.6/$number.patch"
  [[ "$kind" != fork ]] || patch="$ROOT/patches/v0.4.6/fork/$number.patch"
  if [[ "$kind:$number" == fork:9 ]]; then
    git -C "$TEMP/source" apply --check "$ROOT/patches/v0.4.6/fork/10.patch"
    echo 'PASS fork#10 independently before fork#9'
  fi
  if [[ "$kind:$number" == fork:11 ]]; then
    git -C "$TEMP/source" apply --check "$ROOT/patches/v0.4.6/fork/12.patch"
    git -C "$TEMP/source" apply "$ROOT/patches/v0.4.6/fork/12.patch"
    git -C "$TEMP/source" apply --check "$patch"
    git -C "$TEMP/source" apply -R "$ROOT/patches/v0.4.6/fork/12.patch"
    echo 'PASS fork#12 independently before fork#11; fork#11 also applies after fork#12'
  fi
  git -C "$TEMP/source" apply --check "$patch"
  git -C "$TEMP/source" apply "$patch"
  echo "PASS $kind#$number"
done < <("$ROOT/scripts/apply-patches.sh" v0.4.6 "$PRS" "$ROOT/patches" --parse-only)
git -C "$TEMP/source" diff --check
echo 'complete pinned chain passed'
