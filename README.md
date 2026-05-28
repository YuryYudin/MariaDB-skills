# MariaDB-skills

Claude Code marketplace for MariaDB Server + GridGain engineering work — skills,
plugins, and project documentation. Anyone in the engineering org can install
the plugins below and use them on a vanilla project clone with no setup beyond
registering this marketplace once.

## Install

In Claude Code:

```text
/plugin marketplace add YuryYudin/MariaDB-skills
/plugin install mfix
/plugin install mreview
```

Pin to a tagged release if you want stability:

```text
/plugin marketplace add YuryYudin/MariaDB-skills@v0.1.1
```

## Plugins

| Plugin | What it does |
|---|---|
| **mfix** | End-to-end MDEV bug-fix workflow — JIRA URL → reproduce → fix → test → PR. 9 gated phases. Walked end-to-end on MDEV-23676 as the validation target. |
| **mreview** | Code-review orchestration. Reviews staged diffs, commits, ranges, branches, GitHub PRs against the project rulebook. Three strictness tiers. |

Both plugins run their workflow against a per-project rulebook + reference set.
See [Project resolution](#project-resolution) for how the plugins decide which
project they're operating on and where to read docs from.

## Docs

Reference documentation that the plugins consume lives at
[`docs/<project>/`](docs/). One subdirectory per project that opts into
"external docs":

```
docs/
└── mariadb-server/
    ├── review/       — project rulebook (style, anti-patterns, checklist)
    ├── reference/    — deep references (memory, threading, errors, etc.)
    ├── playbooks/    — task playbooks (add SQL function, MTR test, etc.)
    ├── reviewers/    — per-reviewer profiles (vuvova, spetrunia, …)
    └── trees/        — nested CLAUDE.md tree mirroring source layout
        ├── CLAUDE.md
        ├── sql/CLAUDE.md
        ├── sql/docs/
        ├── storage/innobase/CLAUDE.md
        └── mysql-test/CLAUDE.md
```

Adding a new project's docs: create `docs/<project-name>/` with the same five
top-level subdirs and PR it.

## Project resolution

When mfix or mreview runs inside a project repo, it figures out which project
it's in (and where to read docs from) via this cascade:

1. **`$REPO/.claude/project.yaml`** if present (explicit in-tree config)
2. **Auto-detection** by repo signature files (e.g. `sql/sql_yacc.yy` →
   `mariadb-server`); plugins ship a built-in detection table
3. Error: "don't know how to handle this repo — please add `.claude/project.yaml`
   or extend the auto-detect table in the plugin source"

`.claude/project.yaml` (4 lines, optional for projects with a known signature):

```yaml
project: mariadb-server         # which docs/<dir>/ to read
docs_mode: external             # or: in-tree
docs_path: docs/mariadb-server  # only when external (relative to plugin-installed marketplace clone)
docs_ref: v0.1.0                # optional; pin to a marketplace tag
```

`in-tree` projects (like the user's MariaDB-server fork main branch with `.claude/`
present locally) skip the marketplace docs and read from `$REPO/.claude/...`
directly.

## Versioning

Marketplace-wide semver tags (`v0.1.0`, `v0.2.0`, …). Everything in the repo
moves together at each tag. Engineers register the marketplace at a tag for
stability or at HEAD for latest:

```text
/plugin marketplace add YuryYudin/MariaDB-skills@v0.1.1    # pinned
/plugin marketplace add YuryYudin/MariaDB-skills           # main, latest
```

## Syncing docs from MariaDB-server

The MariaDB-server doc tree currently lives canonically on the
[YuryYudin/MariaDB-server `main` branch](https://github.com/YuryYudin/MariaDB-server)
with eventual upstream-PR intent. `docs/mariadb-server/` here is a periodic
snapshot kept aligned via `bin/sync-from-mariadb-server.sh`:

```sh
bin/sync-from-mariadb-server.sh \
    --src ~/Work/GridGain/MariaDB-server \
    --ref main
git diff --stat
git commit -m "sync docs from MariaDB-server@<sha>"
```

Run this whenever the canonical docs have moved meaningfully and you want
engineers without access to the source clone to pick up the changes.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Roughly:

- New plugin: add `plugins/<name>/` with `.claude-plugin/plugin.json` and a SKILL.md
  (or commands, agents, hooks per the Claude Code plugin format); register it
  in `.claude-plugin/marketplace.json`.
- New project's docs: add `docs/<project>/` with `review/`, `reference/`,
  `playbooks/`, `reviewers/`, `trees/` subdirs; extend the auto-detect table
  in plugins that should learn about it.
- Bug fix or improvement to an existing plugin: PR against the plugin's
  directory.

## Repo status

The marketplace is in flux — expect the plugin manifest format, resolver
behavior, and doc layout to evolve through v0.x. Pinning to a tag is
recommended for any consumer who doesn't want surprises.

### v0.1.1 — install / resolver bug-fix

- `resolve-docs.sh` now auto-detects the marketplace clone via a 3-step
  cascade: `$MARIADB_SKILLS_DIR` env var → source-tree (5 levels up) →
  `~/.claude/plugins/marketplaces/<name>/`. Earlier behaviour assumed the
  marketplace was at the 5-level-up location only, which broke when running
  from an installed plugin (whose cache dir doesn't carry `docs/`).
- SKILL.md Phase 0 resolver discovery rewritten to use a glob-based cascade
  instead of `$0` / `$BASH_SOURCE[0]` expressions, which got
  variable-substituted by the Skill renderer when args started with a word.
- Same fix in mreview's `setup-workdir.sh`-discovery block.

### v0.1.0 — initial drop

mfix + mreview as installable plugins, MariaDB-server doc snapshot at
`docs/mariadb-server/`, the manual sync script, marketplace catalog.
