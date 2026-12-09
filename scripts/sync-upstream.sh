#!/usr/bin/env bash
# Sync this repository's main branch with the reference repository on Codeberg.
#
# Usage: scripts/sync-upstream.sh [--push]
#
#   (no --push)  fetch upstream and report whether anything changed
#   --push       fetch, merge upstream/main into main, and push to origin
#
# This mirrors what .github/workflows/sync-upstream.yml does in CI, so the
# same behaviour can be run locally before a scheduled run happens.
set -euo pipefail

UPSTREAM_URL="${UPSTREAM_URL:-https://codeberg.org/StillDeadcode/radiance.git}"
UPSTREAM_BRANCH="${UPSTREAM_BRANCH:-main}"
PUSH=0

for arg in "$@"; do
  case "$arg" in
    --push) PUSH=1 ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

cd "$(git rev-parse --show-toplevel)"

if git remote get-url upstream >/dev/null 2>&1; then
  git remote set-url upstream "$UPSTREAM_URL"
else
  git remote add upstream "$UPSTREAM_URL"
fi

git fetch --prune upstream "$UPSTREAM_BRANCH"

if git merge-base --is-ancestor "upstream/$UPSTREAM_BRANCH" HEAD; then
  echo "upstream/$UPSTREAM_BRANCH is already contained in HEAD; nothing to do."
  exit 0
fi

if ! git merge --ff-only "upstream/$UPSTREAM_BRANCH"; then
  git merge --no-edit "upstream/$UPSTREAM_BRANCH" \
    -m "chore(sync): merge upstream/$UPSTREAM_BRANCH from Codeberg"
fi

if [ "$PUSH" -eq 1 ]; then
  git push origin HEAD:main
  echo "pushed HEAD to origin/main"
else
  echo "merged upstream/$UPSTREAM_BRANCH locally; re-run with --push to publish."
fi
