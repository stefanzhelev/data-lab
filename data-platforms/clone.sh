#!/usr/bin/env bash
# Clones or updates every repo in repos.txt into code/<name>, at the ref the list gives.
# Usage: clone.sh [name ...]   (no names: every repo in the list)
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
list="$here/repos.txt"
code="$here/code"
mkdir -p "$code"

wanted=("$@")
is_wanted() {
  [ ${#wanted[@]} -eq 0 ] && return 0
  local w
  for w in "${wanted[@]}"; do [ "$w" = "$1" ] && return 0; done
  return 1
}

found=0
while read -r name url ref area _; do
  case "$name" in '' | '#'*) continue ;; esac
  is_wanted "$name" || continue
  found=1
  dir="$code/$name"
  echo "== $name ($area) ${ref}"

  if [ -d "$dir/.git" ]; then
    git -C "$dir" fetch --tags --prune origin
  else
    # Partial clone: full history, file contents fetched only when checked out.
    git clone --filter=blob:none "$url" "$dir"
  fi

  if [ "$ref" = "-" ]; then
    branch="$(git -C "$dir" symbolic-ref --short refs/remotes/origin/HEAD | sed 's#^origin/##')"
    git -C "$dir" checkout -q "$branch"
    git -C "$dir" merge -q --ff-only "origin/$branch"
  else
    git -C "$dir" checkout -q "$ref" 2>/dev/null || git -C "$dir" checkout -q "origin/$ref"
  fi
  echo "   at $(git -C "$dir" log -1 --format='%h %cs %s')"
done < "$list"

if [ $found -eq 0 ]; then
  if [ ${#wanted[@]} -eq 0 ]; then echo "No repos listed in $list yet."; else echo "Not in $list: ${wanted[*]}"; exit 1; fi
fi
