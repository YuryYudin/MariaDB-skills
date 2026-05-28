#!/usr/bin/env bash
# sync-from-mariadb-server.sh — copy the canonical MariaDB-server doc tree
# from a MariaDB-server clone into docs/mariadb-server/ in this marketplace.
#
# The canonical doc source lives on the user's MariaDB-server clone's
# `main` branch (eventual upstream-PR target). This script mirrors that
# tree into the marketplace's snapshot so engineers without access to
# that branch can use the skills against a vanilla MariaDB clone.
#
# Usage:
#   bin/sync-from-mariadb-server.sh --src <path-to-MariaDB-server-clone> \
#                                   [--ref <git-ref>]
#
# After running, review the diff and commit it:
#   git diff --stat
#   git add docs/mariadb-server/
#   git commit -m "sync docs from MariaDB-server@<short-sha>"
set -euo pipefail

usage() {
  cat <<EOF
Usage: $0 --src <path> [--ref <ref>]

  --src <path>   Path to a MariaDB-server clone (must contain .git)
  --ref  <ref>   Git ref to read from (default: main)
  --help         This message

After running, review changes with 'git status' and 'git diff --stat',
then commit them.
EOF
}

SRC=""
REF="main"

while [ $# -gt 0 ]; do
  case "$1" in
    --src)  SRC="$2"; shift 2 ;;
    --ref)  REF="$2"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "unknown argument: $1" >&2; usage >&2; exit 64 ;;
  esac
done

[ -n "$SRC" ] || { echo "ERROR: --src is required" >&2; usage >&2; exit 64; }
[ -d "$SRC/.git" ] || { echo "ERROR: $SRC is not a git repo" >&2; exit 1; }

# Locate the marketplace root (this script lives in <root>/bin/)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MARKETPLACE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DEST="$MARKETPLACE_ROOT/docs/mariadb-server"

# Verify the ref exists on the source
if ! git -C "$SRC" rev-parse --verify --quiet "$REF^{commit}" >/dev/null; then
  echo "ERROR: ref '$REF' not found in $SRC" >&2
  exit 1
fi
SRC_SHA=$(git -C "$SRC" rev-parse --short "$REF")
echo "Syncing from $SRC @ $REF ($SRC_SHA) → $DEST"

# Ensure target subdirs exist
mkdir -p "$DEST"/{review,reference,playbooks,reviewers,trees}

# Helper: extract a directory or file from the source ref into a destination.
# Uses 'git archive' to read straight from the ref (no checkout needed).
extract_dir() {
  local src_path="$1" dest_path="$2"
  # Clean the destination so we don't leave stale files
  rm -rf "$dest_path"
  mkdir -p "$dest_path"
  # Pipe a tar of the source path into the destination
  if git -C "$SRC" ls-tree "$REF" -- "$src_path" 2>/dev/null | grep -q .; then
    git -C "$SRC" archive "$REF" -- "$src_path" \
      | tar -x -C "$dest_path" --strip-components="$(echo "$src_path" | tr -cd '/' | wc -c)" 2>/dev/null \
      || git -C "$SRC" archive "$REF" -- "$src_path" \
         | tar -x -C "$dest_path" --strip-components="$(echo "$src_path/" | awk -F/ '{print NF-1}')"
  else
    echo "  (skipping $src_path — not present on $REF)" >&2
  fi
}

extract_file() {
  local src_path="$1" dest_path="$2"
  mkdir -p "$(dirname "$dest_path")"
  if git -C "$SRC" cat-file -e "$REF:$src_path" 2>/dev/null; then
    git -C "$SRC" show "$REF:$src_path" > "$dest_path"
  else
    echo "  (skipping $src_path — not present on $REF)" >&2
  fi
}

# --- 1. Rulebook (.claude/review/*.md → docs/mariadb-server/review/) ---
echo "  review/ ..."
rm -rf "$DEST/review"
mkdir -p "$DEST/review"
git -C "$SRC" ls-tree -r --name-only "$REF" -- .claude/review/ 2>/dev/null \
  | grep -E '\.md$' \
  | while IFS= read -r path; do
      base="$(basename "$path")"
      git -C "$SRC" show "$REF:$path" > "$DEST/review/$base"
    done

# --- 2. Deep references (.claude/reference/) ---
echo "  reference/ ..."
rm -rf "$DEST/reference"
mkdir -p "$DEST/reference"
git -C "$SRC" ls-tree -r --name-only "$REF" -- .claude/reference/ 2>/dev/null \
  | grep -E '\.md$' \
  | while IFS= read -r path; do
      base="$(basename "$path")"
      git -C "$SRC" show "$REF:$path" > "$DEST/reference/$base"
    done

# --- 3. Playbooks (.claude/playbooks/) ---
echo "  playbooks/ ..."
rm -rf "$DEST/playbooks"
mkdir -p "$DEST/playbooks"
git -C "$SRC" ls-tree -r --name-only "$REF" -- .claude/playbooks/ 2>/dev/null \
  | grep -E '\.md$' \
  | while IFS= read -r path; do
      base="$(basename "$path")"
      git -C "$SRC" show "$REF:$path" > "$DEST/playbooks/$base"
    done

# --- 4. Reviewer profiles (.claude/reviewers/) ---
echo "  reviewers/ ..."
rm -rf "$DEST/reviewers"
mkdir -p "$DEST/reviewers"
git -C "$SRC" ls-tree -r --name-only "$REF" -- .claude/reviewers/ 2>/dev/null \
  | grep -E '\.md$' \
  | while IFS= read -r path; do
      base="$(basename "$path")"
      git -C "$SRC" show "$REF:$path" > "$DEST/reviewers/$base"
    done

# --- 5. Trees (nested CLAUDE.md + sql/docs/) ---
# These preserve the source tree structure under trees/, so consumers can
# locate sql/CLAUDE.md at trees/sql/CLAUDE.md, etc.
echo "  trees/ ..."
rm -rf "$DEST/trees"
mkdir -p "$DEST/trees"
git -C "$SRC" ls-tree -r --name-only "$REF" -- \
    CLAUDE.md sql/CLAUDE.md storage/innobase/CLAUDE.md mysql-test/CLAUDE.md sql/docs/ \
    2>/dev/null \
  | grep -E '\.md$' \
  | while IFS= read -r path; do
      out="$DEST/trees/$path"
      mkdir -p "$(dirname "$out")"
      git -C "$SRC" show "$REF:$path" > "$out"
    done

# --- 6. Provenance stamp ---
cat > "$DEST/SYNCED_FROM.txt" <<EOF
This directory is a snapshot from a MariaDB-server clone.

Source:    $SRC
Ref:       $REF
Commit:    $(git -C "$SRC" rev-parse "$REF")
Synced at: $(date -u +%Y-%m-%dT%H:%M:%SZ)
Script:    bin/sync-from-mariadb-server.sh

Do not edit this directory directly. Edit on the MariaDB-server clone's
canonical branch, then re-run the sync script.
EOF

echo ""
echo "Sync complete. Review with:"
echo "    git -C \"$MARKETPLACE_ROOT\" diff --stat"
echo "    git -C \"$MARKETPLACE_ROOT\" status"
