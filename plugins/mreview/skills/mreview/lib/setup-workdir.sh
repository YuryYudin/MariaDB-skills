#!/usr/bin/env bash
# Phase 0 — Setup. Creates $WORK_DIR and populates rulebook + profiles caches
# via the project-resolver cascade (project.yaml → auto-detect → error).
# Idempotent.
set -euo pipefail

if [ $# -lt 1 ] || [ -z "${1:-}" ]; then
  echo "usage: $0 <target-id>" >&2
  echo "  <target-id> = PR number / short SHA / sanitized branch / timestamp" >&2
  exit 64
fi
TARGET_ID="$1"

case "$TARGET_ID" in
  */*|.*) echo "invalid target-id: $TARGET_ID" >&2; exit 64 ;;
esac

WORK_DIR="${MREVIEW_WORK_DIR:-$HOME/.cache/mreview/$TARGET_ID}"

# Locate the resolver. It lives next to this script in the same lib/ dir
# (mreview ships its own copy of resolve-docs.sh — kept in sync with mfix's).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RESOLVER="$SCRIPT_DIR/resolve-docs.sh"
[ -x "$RESOLVER" ] || {
  echo "setup-workdir: resolver not executable: $RESOLVER" >&2
  exit 1
}

# Resolve the project's doc tree (in-tree or marketplace external).
# Run against the current working directory (the user's project repo).
RESOLVED=$("$RESOLVER" "$(pwd)") || {
  echo "setup-workdir: resolver failed" >&2
  exit 1
}
eval "$RESOLVED"

mkdir -p "$WORK_DIR"/{rulebook,profiles,agents}

# Copy rulebook into the work dir so it survives any branch switches
# during the review session.
if [ -d "$RESOLVED_REVIEW" ]; then
  find "$RESOLVED_REVIEW" -maxdepth 1 -type f -name '*.md' -print0 \
    | xargs -0 -I{} cp {} "$WORK_DIR/rulebook/"
fi

# Copy reviewer profiles if present (may be empty for some projects).
if [ -d "$RESOLVED_REVIEWERS" ]; then
  find "$RESOLVED_REVIEWERS" -maxdepth 1 -type f -name '*.md' -print0 \
    | xargs -0 -I{} cp {} "$WORK_DIR/profiles/" 2>/dev/null || true
fi

echo "$WORK_DIR"
