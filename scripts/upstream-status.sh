#!/usr/bin/env bash
# Report how far this mirror is behind the Codeberg upstream.
#
# Prints:
#   - the upstream commit currently on Codeberg
#   - the upstream commit this mirror last synced
#   - how many upstream commits are not yet mirrored
#   - the local/remote mirror HEADs
set -euo pipefail

UPSTREAM_URL="${UPSTREAM_URL:-https://codeberg.org/StillDeadcode/radiance.git}"
UPSTREAM_BRANCH="${UPSTREAM_BRANCH:-main}"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if ! git remote get-url upstream >/dev/null 2>&1; then
  git remote add upstream "$UPSTREAM_URL"
fi

git fetch --quiet --prune upstream "$UPSTREAM_BRANCH" || {
  echo "failed to fetch upstream; check network access to $UPSTREAM_URL" >&2
  exit 1
}

UPSTREAM_SHA="$(git rev-parse "upstream/$UPSTREAM_BRANCH")"
LOCAL_SHA="$(git rev-parse HEAD)"
REMOTE_SHA="$(git rev-parse origin/main 2>/dev/null || echo 'unknown')"

# The commit this mirror last synced from upstream: the most recent upstream
# commit reachable from HEAD.
SYNCED_SHA="$(git merge-base HEAD "upstream/$UPSTREAM_BRANCH" 2>/dev/null || echo none)"

BEHIND="$(git rev-list --count "HEAD..upstream/$UPSTREAM_BRANCH" 2>/dev/null || echo 0)"
AHEAD="$(git rev-list --count "upstream/$UPSTREAM_BRANCH..HEAD" 2>/dev/null || echo 0)"

echo "upstream ($UPSTREAM_BRANCH): $UPSTREAM_SHA"
echo "last synced upstream commit: $SYNCED_SHA"
echo "local HEAD:                  $LOCAL_SHA"
echo "origin/main:                 $REMOTE_SHA"
echo
echo "upstream commits not mirrored: $BEHIND"
echo "local commits not in upstream: $AHEAD"
echo

if [ "$BEHIND" -eq 0 ]; then
  echo "status: up to date"
else
  echo "status: $BEHIND upstream commit(s) pending sync"
  echo "       run 'gh workflow run sync-upstream.yml' or 'scripts/sync-upstream.sh --push'"
fi
