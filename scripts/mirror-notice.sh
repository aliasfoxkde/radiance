#!/usr/bin/env bash
# Render the mirror notice at the top of README.md.
#
# The notice is kept in docs/MIRROR_NOTICE.md as the single source of truth.
# This script copies it into README.md, replacing any previous copy of the
# block delimited by the BEGIN/END MIRROR NOTICE markers. It is idempotent,
# and it is re-run after every upstream sync so that upstream README
# changes do not silently remove the attribution.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

NOTICE_FILE="docs/MIRROR_NOTICE.md"
TARGET="README.md"
BEGIN="<!-- BEGIN MIRROR NOTICE -->"
END="<!-- END MIRROR NOTICE -->"

[ -f "$NOTICE_FILE" ] || { echo "missing $NOTICE_FILE" >&2; exit 1; }
[ -f "$TARGET" ] || { echo "missing $TARGET" >&2; exit 1; }

python3 - "$NOTICE_FILE" "$TARGET" "$BEGIN" "$END" <<'PY'
import sys

notice_path, target_path, begin, end = sys.argv[1:5]
notice = open(notice_path, encoding="utf-8").read().strip()
target = open(target_path, encoding="utf-8").read()

# The notice file may itself carry the markers; use its inner content only.
if begin in notice and end in notice:
    notice = notice.split(begin, 1)[1].split(end, 1)[0].strip()

block = f"{begin}\n{notice}\n{end}"

if begin in target and end in target:
    head = target.split(begin)[0]
    tail = target.split(end, 1)[1]
    new = f"{head}{block}{tail}"
else:
    new = f"{block}\n\n{target}"

if new != target:
    open(target_path, "w", encoding="utf-8").write(new)
    print("mirror notice applied to README.md")
else:
    print("mirror notice already up to date in README.md")
PY
