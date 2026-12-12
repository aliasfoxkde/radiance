#!/usr/bin/env bash
# Resolve a conflicted merge of upstream/main into the mirror.
#
# Called after `git merge upstream/main` leaves conflicts. This is a mirror,
# so upstream is the source of truth: for every conflicted path, the content
# in upstream/main wins. Paths that upstream does not have are paths upstream
# deleted, so they are removed.
#
# Resolving this way means the mirror never wedges: a conflict cannot leave
# the sync permanently unable to complete.
#
# The caller's merge is left staged and ready to commit.
set -euo pipefail

UPSTREAM_REF="${1:-upstream/main}"

if [ "$#" -gt 1 ]; then
  echo "usage: $0 [upstream-ref]" >&2
  exit 2
fi

if ! git rev-parse -q --verify MERGE_HEAD >/dev/null; then
  echo "no merge in progress" >&2
  exit 1
fi

conflicts="$(git diff --name-only --diff-filter=U)"
if [ -z "$conflicts" ]; then
  echo "merge failed without leaving conflicts; aborting." >&2
  git merge --abort || true
  exit 1
fi

echo "Resolving conflicts with upstream's content:"
while IFS= read -r path; do
  [ -n "$path" ] || continue
  if git cat-file -e "$UPSTREAM_REF:$path" 2>/dev/null; then
    git checkout --theirs -- "$path"
    git add -- "$path"
    echo "  $path -> upstream version"
  else
    # Upstream removed this path; the mirror follows.
    git rm -q --force -- "$path"
    echo "  $path -> removed (upstream deleted it)"
  fi
done <<< "$conflicts"
