# mfix

End-to-end MariaDB MDEV bug-fix workflow as a Claude Code skill. Walks a JIRA
MDEV ticket from a URL through 9 gated phases to a properly-formatted PR with
a regression test, automated pre-commit review, and a wider local-suite green.

## Install

```text
/plugin marketplace add YuryYudin/MariaDB-skills
/plugin install mfix
```

## Invoke

Inside a Claude Code session:

> fix MDEV-23676

or paste a JIRA URL:

> https://jira.mariadb.org/browse/MDEV-23676

The skill auto-loads.

## How it locates project docs

mfix needs a per-project rulebook (`review/`, `reference/`, `playbooks/`).
On first phase it resolves where those live via this cascade:

1. **`$REPO/.claude/project.yaml`** in-tree config (optional)
2. **Auto-detection** by repo signature (`sql/sql_yacc.yy` → `mariadb-server`)
3. **Error** with a hint to add project.yaml or extend the auto-detect table

`.claude/project.yaml` (in-tree mode example — docs come from your local
`.claude/` tree):

```yaml
project: mariadb-server
docs_mode: in-tree
```

`.claude/project.yaml` (external mode example — docs come from the marketplace
clone at `docs/mariadb-server/`):

```yaml
project: mariadb-server
docs_mode: external
docs_path: docs/mariadb-server
```

If your marketplace clone is somewhere other than the default install location,
set `MARIADB_SKILLS_DIR=/path/to/MariaDB-skills` in your environment.

## Supported projects (auto-detect table)

| Signature file | Project |
|---|---|
| `sql/sql_yacc.yy` | `mariadb-server` |
| `server/maxscale.cnf.template` | `maxscale` |
| `storage/columnstore/columnstore` | `columnstore` |
| `modules/core/build.gradle` | `gridgain-core` |

Adding a new project: PR to `plugins/mfix/skills/mfix/lib/resolve-docs.sh`
and to `docs/<new-project>/` in the marketplace.

## Workflow phases

```
1. Discover     → JIRA fetched, key facts extracted
2. Plan         → Target branch, reviewer, test home, prior fixes
3. Branch+build → Debug build of target branch exists locally
4. Reproduce    → Crash/assertion reproduced; root SQL captured
5. Investigate  → Cause located; design decided (sibling-pattern check)
6. Fix          → Minimal patch; reproducer passes; prior bug still fixed
7. Test         → Regression test added; wider MTR suite green
7.5. Auto-review→ code-reviewer + silent-failure-hunter run; blockers resolved
8. Commit+PR    → Single squashed commit; checklist walked
```

Each phase is gated — the skill won't advance until the phase's deliverable
is on disk.

## Validation

Used as the canonical validation target for MDEV-23676 — see SKILL_VALIDATION.md
in this directory.
