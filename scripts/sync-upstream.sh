#!/usr/bin/env bash
# Sync this repository's main branch with the reference repository on Codeberg.
#
# Usage: scripts/sync-upstream.sh [--push]
#
#   (no --push)  fetch upstream, report whether anything changed
#   --push       fetch, merge upstream/main into main, and push to origin
#
# This mirrors what .github/workflows/sync-upstream.yml does in CI, so the
# same behaviour can be run locally before a scheduled run happens.
#
# The upstream README is authoritative: if the merge conflicts in README.md,
# upstream's version wins and the mirror notice is re-applied on top. Any
# other conflict aborts the sync so a human can resolve it.
set -euo pipefail

UPSTREAM_URL="${UPSTREAM_URL:-https://codeberg.org/StillDeadcode/radiance.git}"
UPSTREAM_BRANCH="${UPSTREAM_BRANCH:-main}"
PUSH=0

for arg in "$@"; do
  case "$arg" in
    --push) PUSH=1 ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# A merge creates a commit, which needs an identity. Fail loudly rather than
# mid-merge if none is configured.
if ! git config user.email >/dev/null && ! git config --global user.email >/dev/null; then
  echo "no git identity configured; set user.name and user.email" >&2
  exit 1
fi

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

if git merge --ff-only "upstream/$UPSTREAM_BRANCH"; then
  echo "fast-forwarded to upstream/$UPSTREAM_BRANCH"
else
  if ! git merge --no-edit "upstream/$UPSTREAM_BRANCH" \
       -m "chore(sync): merge upstream/$UPSTREAM_BRANCH from Codeberg"; then
    conflicts="$(git diff --name-only --diff-filter=U)"
    if [ "$conflicts" = "README.md" ]; then
      echo "README.md conflicted; taking upstream's README and re-applying the notice"
      git checkout --theirs README.md
      git add README.md
      git commit --no-edit
    else
      echo "merge conflict in: $conflicts" >&2
      echo "abort the merge with 'git merge --abort' and resolve manually." >&2
      exit 1
    fi
  fi
fi

# Re-apply the mirror notice: upstream owns README.md content, but the
# attribution banner is a local addition that must survive every sync.
bash scripts/mirror-notice.sh

if ! git diff --quiet; then
  git add README.md
  git commit -m "docs: re-apply mirror notice after upstream sync"
  echo "committed mirror notice refresh"
fi

if [ "$PUSH" -eq 1 ]; then
  git push origin HEAD:main
  echo "pushed HEAD to origin/main"
else
  echo "merged upstream/$UPSTREAM_BRANCH locally; re-run with --push to publish."
fi
