#!/usr/bin/env bash
# Pushes the current branch, then on <host> checks it out in <dir> and runs `make install`.
# Usage: scripts/remote-install.sh <host> <dir>
set -euo pipefail

if (( $# != 2 )); then
  echo "Usage: $0 <host> <dir>" >&2
  exit 2
fi
host="$1"
dir="$2"

cd "$(dirname "$0")/.."
branch=$(git branch --show-current)
if [[ -z "$branch" ]]; then
  echo "Detached HEAD: check out a branch first." >&2
  exit 1
fi
if [[ -n "$(git status --porcelain)" ]]; then
  echo "Warning: uncommitted changes stay on this machine and will not be installed." >&2
fi

echo "==> Pushing $branch"
git push -u origin HEAD

# --ff-only stops instead of overwriting if the remote checkout has diverged.
q_dir=$(printf '%q' "$dir")
q_branch=$(printf '%q' "$branch")
remote="set -e
cd $q_dir
git fetch origin
git switch $q_branch 2>/dev/null || git switch -c $q_branch --track origin/$q_branch
git merge --ff-only origin/$q_branch
make install"

echo "==> Installing $branch on $host:$dir"
ssh "$host" "$remote"
