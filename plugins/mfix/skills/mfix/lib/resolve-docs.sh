#!/usr/bin/env bash
# resolve-docs.sh — locate the project's doc tree for the calling skill.
#
# Cascade (first match wins):
#   1) $PROJECT_REPO/.claude/project.yaml  — explicit per-project config
#   2) auto-detect by repo signatures      — table below
#   3) error
#
# Outputs to stdout (eval-friendly KEY=VALUE lines):
#   RESOLVED_PROJECT=<name>
#   RESOLVED_MODE=in-tree | external
#   RESOLVED_DOCS_ROOT=<abs path>      — root of resolved docs
#   RESOLVED_REVIEW=<abs path>         — review/ (rulebook)
#   RESOLVED_REFERENCE=<abs path>      — reference/ (deep refs)
#   RESOLVED_PLAYBOOKS=<abs path>      — playbooks/
#   RESOLVED_REVIEWERS=<abs path>      — reviewers/ (may not exist)
#   RESOLVED_TREES=<abs path>          — root from which to read nested CLAUDE.md
#
# In `in-tree` mode the project repo itself supplies the docs:
#   REVIEW    = $PROJECT_REPO/.claude/review
#   REFERENCE = $PROJECT_REPO/.claude/reference
#   PLAYBOOKS = $PROJECT_REPO/.claude/playbooks
#   REVIEWERS = $PROJECT_REPO/.claude/reviewers
#   TREES     = $PROJECT_REPO                       (so CLAUDE.md is $TREES/CLAUDE.md)
#
# In `external` mode docs come from the marketplace's docs/<project>/:
#   REVIEW    = $MARKETPLACE/docs/<project>/review
#   ...
#   TREES     = $MARKETPLACE/docs/<project>/trees   (so CLAUDE.md is $TREES/CLAUDE.md)
#
# Marketplace location is auto-detected. The script looks in (first match wins):
#   1. $MARIADB_SKILLS_DIR  — explicit override
#   2. 5 levels up from the script — works when running from a source-tree
#      checkout of YuryYudin/MariaDB-skills (plugins/<n>/skills/<s>/lib/ → root)
#   3. ~/.claude/plugins/marketplaces/<marketplace-name>/ — works when running
#      from the installed plugin location (cache/<marketplace>/<plugin>/<ver>/...
#      doesn't carry the docs/ tree; the marketplaces/ clone does)
set -euo pipefail

PROJECT_REPO="${1:-$(pwd)}"

if ! cd "$PROJECT_REPO" 2>/dev/null; then
  echo "resolve-docs: project repo not found: $PROJECT_REPO" >&2
  exit 1
fi
PROJECT_REPO="$(pwd)"

err() { echo "resolve-docs: $*" >&2; }

# Locate the marketplace root (containing docs/<project>/ subdirs)
resolve_marketplace() {
  # 1. Explicit override
  if [ -n "${MARIADB_SKILLS_DIR:-}" ]; then
    [ -d "$MARIADB_SKILLS_DIR/docs" ] || {
      err "MARIADB_SKILLS_DIR=$MARIADB_SKILLS_DIR has no docs/ subdir"
      exit 1
    }
    echo "$MARIADB_SKILLS_DIR"
    return
  fi

  local script
  script="$(readlink -f "${BASH_SOURCE[0]}")"

  # 2. Source-tree checkout: plugins/<n>/skills/<s>/lib/ → 5 levels up gives
  # the marketplace repo root, which has docs/ next to plugins/.
  local cand_dev
  cand_dev="$(cd "$(dirname "$script")/../../../../.." 2>/dev/null && pwd)" || true
  if [ -n "$cand_dev" ] && [ -d "$cand_dev/docs" ] && [ -d "$cand_dev/plugins" ]; then
    echo "$cand_dev"
    return
  fi

  # 3. Installed plugin: cache/<marketplace-name>/<plugin>/<ver>/skills/<s>/lib/
  # → 5 levels up gives cache/<marketplace-name>/ which is a per-plugin cache
  # dir (no docs/). Derive the marketplace name from its basename and look in
  # ~/.claude/plugins/marketplaces/<marketplace-name>/ which carries the full
  # repo clone with the docs/ tree.
  local marketplace_name cand_installed
  marketplace_name="$(basename "$cand_dev" 2>/dev/null)"
  cand_installed="$HOME/.claude/plugins/marketplaces/$marketplace_name"
  if [ -d "$cand_installed/docs" ]; then
    echo "$cand_installed"
    return
  fi

  # 4. Last-ditch: scan ~/.claude/plugins/marketplaces/ for a clone that has
  # docs/ AND a plugins/ entry matching this script's containing plugin.
  local script_plugin
  script_plugin="$(echo "$script" | sed -E 's|.*/plugins/([^/]+)/.*|\1|')"
  if [ -d "$HOME/.claude/plugins/marketplaces" ]; then
    local entry
    for entry in "$HOME/.claude/plugins/marketplaces"/*; do
      if [ -d "$entry/docs" ] && [ -d "$entry/plugins/$script_plugin" ]; then
        echo "$entry"
        return
      fi
    done
  fi

  err "marketplace clone with docs/ not found"
  err "  tried: $cand_dev (source tree)"
  err "         $cand_installed (installed plugin)"
  err "  set MARIADB_SKILLS_DIR to point at a clone of YuryYudin/MariaDB-skills"
  exit 1
}

MARKETPLACE="$(resolve_marketplace)"

# Tiny YAML reader: grep first 'key: value' line, strip comments and quotes.
read_yaml_value() {
  local key="$1" file="$2"
  grep -E "^${key}:" "$file" 2>/dev/null \
    | head -1 \
    | sed -E "s/^${key}:[[:space:]]*//; s/[[:space:]]*#.*//; s/^[\"']//; s/[\"']$//"
}

# Auto-detect table: <project-name>:<signature-path-relative-to-repo>
# When multiple match, the first wins — order matters.
AUTODETECT_TABLE=(
  "mariadb-server:sql/sql_yacc.yy"
  "maxscale:server/maxscale.cnf.template"
  "columnstore:storage/columnstore/columnstore"
  "gridgain-core:modules/core/build.gradle"
)

PROJECT=""
MODE=""

# ----------------------------------------------------------------------
# Step 1: try $PROJECT_REPO/.claude/project.yaml
# ----------------------------------------------------------------------
PROJECT_YAML="$PROJECT_REPO/.claude/project.yaml"
if [ -f "$PROJECT_YAML" ]; then
  PROJECT="$(read_yaml_value project "$PROJECT_YAML")"
  MODE="$(read_yaml_value docs_mode "$PROJECT_YAML")"
  [ -z "$PROJECT" ] && { err "project.yaml at $PROJECT_YAML is missing 'project:' key"; exit 1; }
  [ -z "$MODE" ] && MODE=in-tree
fi

# ----------------------------------------------------------------------
# Step 2: auto-detect if project.yaml didn't resolve
# ----------------------------------------------------------------------
if [ -z "$PROJECT" ]; then
  for entry in "${AUTODETECT_TABLE[@]}"; do
    name="${entry%%:*}"
    signature="${entry#*:}"
    if [ -e "$PROJECT_REPO/$signature" ]; then
      PROJECT="$name"
      break
    fi
  done
  if [ -z "$PROJECT" ]; then
    err "no .claude/project.yaml found in $PROJECT_REPO"
    err "and no auto-detect signature matched"
    err "either add .claude/project.yaml or extend the table in resolve-docs.sh"
    exit 1
  fi
  MODE=external  # auto-detected projects default to external docs
fi

# ----------------------------------------------------------------------
# Step 3: resolve doc paths based on mode
# ----------------------------------------------------------------------
case "$MODE" in
  in-tree)
    REVIEW="$PROJECT_REPO/.claude/review"
    REFERENCE="$PROJECT_REPO/.claude/reference"
    PLAYBOOKS="$PROJECT_REPO/.claude/playbooks"
    REVIEWERS="$PROJECT_REPO/.claude/reviewers"
    TREES="$PROJECT_REPO"
    DOCS_ROOT="$PROJECT_REPO/.claude"
    ;;
  external)
    DOCS_PATH="$(read_yaml_value docs_path "$PROJECT_YAML" 2>/dev/null || true)"
    [ -z "$DOCS_PATH" ] && DOCS_PATH="docs/$PROJECT"
    DOCS_ROOT="$MARKETPLACE/$DOCS_PATH"
    if [ ! -d "$DOCS_ROOT" ]; then
      err "external docs not found at $DOCS_ROOT"
      err "(set MARIADB_SKILLS_DIR if the marketplace clone is elsewhere)"
      exit 1
    fi
    REVIEW="$DOCS_ROOT/review"
    REFERENCE="$DOCS_ROOT/reference"
    PLAYBOOKS="$DOCS_ROOT/playbooks"
    REVIEWERS="$DOCS_ROOT/reviewers"
    TREES="$DOCS_ROOT/trees"
    ;;
  *)
    err "unknown docs_mode: '$MODE' (expected: in-tree | external)"
    exit 1
    ;;
esac

# ----------------------------------------------------------------------
# Step 4: sanity-check and emit
# ----------------------------------------------------------------------
[ -d "$REVIEW" ] || { err "REVIEW dir missing: $REVIEW"; exit 1; }

cat <<EOF
RESOLVED_PROJECT=$PROJECT
RESOLVED_MODE=$MODE
RESOLVED_DOCS_ROOT=$DOCS_ROOT
RESOLVED_REVIEW=$REVIEW
RESOLVED_REFERENCE=$REFERENCE
RESOLVED_PLAYBOOKS=$PLAYBOOKS
RESOLVED_REVIEWERS=$REVIEWERS
RESOLVED_TREES=$TREES
EOF
