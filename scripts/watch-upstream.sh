#!/usr/bin/env bash
# Watch the Codeberg upstream and trigger a sync when it moves.
#
# Intended to run on a timer (see deploy/radiance-sync-watch.timer and
# .service) on an always-on host. It compares upstream/main against the
# GitHub mirror's main and, when upstream is ahead, dispatches the
# "Sync upstream (Codeberg)" GitHub Actions workflow, which performs the
# actual merge and push.
#
# Usage: scripts/watch-upstream.sh [--dry-run]
#
# Environment:
#   UPSTREAM_URL      default https://codeberg.org/StillDeadcode/radiance.git
#   UPSTREAM_BRANCH   default main
#   GITHUB_REPO       default aliasfoxkde/radiance
#   WORKFLOW_FILE     default sync-upstream.yml
set -euo pipefail

UPSTREAM_URL="${UPSTREAM_URL:-https://codeberg.org/StillDeadcode/radiance.git}"
UPSTREAM_BRANCH="${UPSTREAM_BRANCH:-main}"
GITHUB_REPO="${GITHUB_REPO:-aliasfoxkde/radiance}"
WORKFLOW_FILE="${WORKFLOW_FILE:-sync-upstream.yml}"
DRY_RUN=0

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

log() { echo "[watch-upstream $(date -Is)] $*"; }

if ! git remote get-url upstream >/dev/null 2>&1; then
  git remote add upstream "$UPSTREAM_URL"
else
  git remote set-url upstream "$UPSTREAM_URL"
fi

git fetch --quiet --prune upstream "$UPSTREAM_BRANCH" || {
  log "fetch failed; will retry on the next tick"
  exit 0
}
git fetch --quiet --prune origin main || {
  log "fetch of origin/main failed; will retry on the next tick"
  exit 0
}

UPSTREAM_SHA="$(git rev-parse "upstream/$UPSTREAM_BRANCH")"
MIRROR_SHA="$(git rev-parse origin/main)"

if git merge-base --is-ancestor "$UPSTREAM_SHA" "$MIRROR_SHA"; then
  log "upstream $UPSTREAM_SHA is already mirrored at $MIRROR_SHA; nothing to do"
  exit 0
fi

BEHIND="$(git rev-list --count "$MIRROR_SHA..$UPSTREAM_SHA")"
log "upstream $UPSTREAM_SHA is $BEHIND commit(s) ahead of the mirror ($MIRROR_SHA); dispatching sync"

if [ "$DRY_RUN" -eq 1 ]; then
  log "dry run: would run 'gh workflow run $WORKFLOW_FILE --repo $GITHUB_REPO'"
  exit 0
fi

gh workflow run "$WORKFLOW_FILE" --repo "$GITHUB_REPO" \
  --ref main
log "dispatched workflow $WORKFLOW_FILE on $GITHUB_REPO"
