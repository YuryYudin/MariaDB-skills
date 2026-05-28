# Contributing to MariaDB-skills

Quick reference for adding skills, plugins, and docs to the marketplace.

## Adding a new plugin

A plugin is a directory under `plugins/` with at minimum:

```
plugins/<name>/
├── .claude-plugin/
│   └── plugin.json          ← manifest
├── skills/                  ← any number of skills
│   └── <skill-name>/
│       └── SKILL.md
└── README.md                ← user-facing description
```

`.claude-plugin/plugin.json` minimum shape:

```json
{
  "name": "<plugin-name>",
  "version": "0.1.0",
  "description": "One sentence."
}
```

Then add an entry to `.claude-plugin/marketplace.json`:

```json
{
  "name": "<plugin-name>",
  "source": "./plugins/<plugin-name>",
  "version": "0.1.0",
  "description": "...",
  "category": ["..."],
  "tags": ["..."]
}
```

## Adding docs for a new project

```
docs/<project>/
├── review/        ← rulebook (style, anti-patterns, checklist)
├── reference/     ← deep references (memory, threading, ...)
├── playbooks/     ← task playbooks (add SQL function, MTR test, ...)
├── reviewers/     ← per-reviewer profiles (optional)
└── trees/         ← nested CLAUDE.md files mirroring source layout
```

Then teach the relevant plugins to detect the project by extending their
auto-detect table — see `plugins/mfix/skills/mfix/lib/resolve-docs.sh` and
the equivalent in mreview.

## Modifying an existing skill

Edit files under `plugins/<name>/skills/<skill>/`. Keep the resolver entry
points untouched unless you're intentionally changing the resolution cascade
(in which case update the README's "Project resolution" section too).

## Sync from a project's canonical source

Some projects (like MariaDB-server) keep their docs canonically in their own
repo (on a long-lived branch) with eventual upstream-PR intent. The snapshot
in `docs/<project>/` is kept in sync via a per-project script under `bin/`:

```sh
bin/sync-from-mariadb-server.sh --src ~/clones/MariaDB-server --ref main
git status
git diff --stat
git commit -m "sync docs from MariaDB-server@<short-sha>"
```

If you're adding sync support for a new project, follow the same shape
(`bin/sync-from-<project>.sh`).

## Versioning + tagging

Marketplace-wide semver: `v0.1.0`, `v0.2.0`, … When you land a non-trivial
change that engineers might want to opt into deliberately, bump the tag:

```sh
git tag -a v0.1.1 -m "Description of what changed"
git push origin v0.1.1
```

`.claude-plugin/marketplace.json` carries the same version as the tag. Engineers can pin
via `/plugin marketplace add YuryYudin/MariaDB-skills@v0.1.1`.

Semantic-versioning intent:

- **MAJOR**: breaking change to plugin manifest format, resolver contract,
  or .claude-plugin/marketplace.json schema.
- **MINOR**: new plugin, new docs/<project>/, new feature in an existing
  plugin.
- **PATCH**: bug fix in a plugin or doc, sync from a canonical source,
  typo / clarification.

## PR template

Use the brief:

> What does this PR add or change? Who benefits? What did you test? What's
> the version-bump implication?

CODEOWNERS will route plugin-specific PRs to the plugin's owner (TBD).

## What lives WHERE

| Sensitive content | Goes to |
|---|---|
| Reviewer profiles naming individuals | `docs/<project>/reviewers/` (this repo is org-internal) |
| Personal MDEVs / internal tickets in examples | Sanitize or drop |
| Internal URLs / credentials | Never |
| Customer-specific anything | Never |

If something looks borderline, ask before committing.
