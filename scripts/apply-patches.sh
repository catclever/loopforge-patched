#!/usr/bin/env bash
set -euo pipefail

usage() { echo "usage: $0 TAG PRS PATCH_ROOT [--parse-only]" >&2; exit 2; }
[[ $# -ge 2 ]] || usage
TAG=$1; PRS=$2; PATCH_ROOT=${3:-../ops/patches}; MODE=${4:-}
UPSTREAM_REPO=${UPSTREAM_REPO:-Tencent/LoopForge}
FORK_REPO=${FORK_REPO:-catclever/LoopForge}

parse_entry() {
  local entry=$1
  if [[ $entry =~ ^fork#([1-9][0-9]*)$ ]]; then
    printf 'fork %s\n' "${BASH_REMATCH[1]}"
  elif [[ $entry =~ ^[1-9][0-9]*$ ]]; then
    printf 'upstream %s\n' "$entry"
  else
    echo "::error::Invalid PR entry '${entry}'; expected <number> or fork#<number>" >&2
    return 1
  fi
}

if [[ $MODE == --parse-only ]]; then
  for entry in $PRS; do parse_entry "$entry"; done
  exit 0
fi

for entry in $PRS; do
  read -r source number < <(parse_entry "$entry")
  repo=$UPSTREAM_REPO
  [[ $source == fork ]] && repo=$FORK_REPO
  if [[ $source == fork ]]; then
    patch_file="${PATCH_ROOT}/${TAG}/fork/${number}.patch"
    label="fork PR #${number}"
  else
    patch_file="${PATCH_ROOT}/${TAG}/${number}.patch"
    label="upstream PR #${number}"
  fi
  has_pinned=false
  [[ -f "$patch_file" ]] && has_pinned=true

  info=$(gh api "repos/${repo}/pulls/${number}") || { echo "::error::Unable to query ${repo} PR #${number}" >&2; exit 1; }
  merged=$(jq -r .merged <<<"$info")
  state=$(jq -r .state <<<"$info")

  if [[ $source == upstream && $merged == true ]]; then
    merge_sha=$(jq -r .merge_commit_sha <<<"$info")
    if git cat-file -e "${merge_sha}^{commit}" 2>/dev/null && git merge-base --is-ancestor "$merge_sha" HEAD; then
      echo "PR #${number} from ${repo} is already included in ${TAG}, skipping."
      continue
    fi
    echo "PR #${number} is merged upstream but not in ${TAG}; applying."
  elif [[ $merged != true && $state != open && $has_pinned != true ]]; then
    echo "::error::PR #${number} from ${repo} was closed without merging and has no pinned patch!" >&2
    exit 1
  elif [[ $merged != true && $state != open ]]; then
    echo "PR #${number} from ${repo} is closed/unmerged; applying pinned patch."
  fi

  if [[ -f $patch_file ]]; then
    echo "Applying pinned ${label} patch ${patch_file}..."
    git apply --check "$patch_file" || { echo "::error::Patch check failed for ${label}; stopping to avoid duplicate or partial application." >&2; exit 1; }
    git apply "$patch_file"
  else
    diff_file="/tmp/loopforge-${source}-${number}.diff"
    echo "No pinned patch for ${label}; fetching ${repo} diff..."
    curl -fsSL "https://github.com/${repo}/pull/${number}.diff" -o "$diff_file" || { echo "::error::Unable to fetch ${repo} PR #${number} diff" >&2; exit 1; }
    git apply --check "$diff_file" || { echo "::error::Diff check failed for ${label}; stopping to avoid duplicate or partial application." >&2; exit 1; }
    git apply "$diff_file"
  fi
done
