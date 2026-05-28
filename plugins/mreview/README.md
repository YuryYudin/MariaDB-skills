# mreview

Code-review orchestration for MariaDB Server as a Claude Code skill. Reviews
a diff — staged, working-tree, single commit, range, branch, or GitHub PR —
against the project rulebook by dispatching `pr-review-toolkit` agents in
parallel and synthesising their output into a single structured report with
a verdict.

## Install

```text
/plugin marketplace add YuryYudin/MariaDB-skills
/plugin install mreview
```

## Invoke

| Form | Meaning |
|---|---|
| `mreview` | Auto-detect target from working-tree state |
| `mreview --staged` | Staged diff only (pre-commit review) |
| `mreview --working` | Uncommitted diff only |
| `mreview <SHA>` | Single local commit (7–40 hex chars) |
| `mreview A..B` | Local commit range |
| `mreview <branch>` | Branch vs auto-detected merge-base |
| `mreview 4869` | GitHub PR (assumed `MariaDB/server`) |
| `mreview MariaDB/server#4869` | GitHub PR with explicit repo |
| `mreview MDEV-23676` | Lookup the PR for the MDEV via `gh pr list` |

Strictness tiers (default `--standard`):

| Tier | Agents | Wall time |
|---|---|---|
| `--quick` | `code-reviewer` | ~3 min |
| `--standard` | `code-reviewer` + `silent-failure-hunter` | ~7 min |
| `--deep` | All five `pr-review-toolkit` agents | ~12 min |

## How it locates project docs

Same cascade as mfix:

1. `$REPO/.claude/project.yaml` (in-tree config)
2. Auto-detection by repo signature (`sql/sql_yacc.yy` → `mariadb-server`)
3. Error

See [the mfix README](../mfix/README.md#how-it-locates-project-docs) for the
full details — both plugins ship the same `resolve-docs.sh` resolver.

## Phase 7.5 of mfix

mfix delegates its automated review step to this skill via:

```text
Skill mreview --staged --standard --no-profile --no-post
```

The result is consumed by mfix's Phase 7.5 gate.

## Validation

Standalone validation runs: see SKILL_VALIDATION.md in this directory.
