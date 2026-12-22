# Files for agents

The rules, the guides and the rules for who builds on Commerce are complete for what is on `master`, and a test holds them.

## Done

- **`AGENTS.md`** says the order: the `mishka-code-design` skill, the hard rules, the area's guide, the issue. It has what the
  code does not show, each rule with its reason, and points to the rest. The rules keep their numbers.
- **`dependency-rules.md`** has the links to the usage rules of the dependencies, each once, where `mix usage_rules.sync` writes.
- **`.claude/skills/verify/`** says how to see a change work, and **`REVIEW.md`** what matters in a review.
- **The skill** has the testing rules of its two copies, each once. Its new lines for every Mishka repo: `__fragments` in the
  list of folders; no comment above a `defp`; a dated decision of the owner in a repo's `AGENTS.md` stands over "one PR a
  repo"; the migration extension is public. They wait to be brought to the shared copy.
- **A guide per built area**: `catalogue`, `buyers`, `stock`, `store`, `tables-and-forms`, `events-and-plugins`, `test-kit`.
- **`usage-rules.md` and `usage-rules/`**, in the package: every event with its payload, what a plugin may change, what a
  refusal looks like and whether it runs yet; places, kinds, settings, tests. The examples are `test/support/my_shop/` and
  `test/usage_rules/`.
- **`docs/adr/README.md`** lists the decisions, `docs/INDEX.md` the handoffs by area.
- **"Landing" in `docs/contracts.md`**: what a landing updates or names as not needed.
- **`test/mishka_commerce/agent_files_test.exs`** fails when any of this goes stale (`docs/guardrails.md`).

## What the next lane must know

| You | The test asks for |
|---|---|
| fire an event, draw a place, add a kind's contract | its row in `usage-rules/` says "now", with the payload |
| put the first code in an area's folder | `docs/agents/<area>.md` |
| add a page under `docs/`, an ADR or a handoff | its line in `docs/INDEX.md` or `docs/adr/README.md` |
| change an example of the usage rules | the same text in the page |
| merge the Ask and Tell changes (lane `shape`) | the payloads stay as the page has them, or the page changes with them; take the list of copies out of `events-and-plugins.md` |

## Why `AGENTS.md` is short

It is read in every session, so a line in it costs every task, and a rule among many is followed less. The owner asked for
an audit after two articles and approved its list (2026-12-22):
[getting the most out of Opus 5.6](https://claude.dev/blog/getting-the-most-out-of-opus-5-6/) and
[rethinking Claude Code best practices](https://claude.dev/blog/rethinking-claude-code-best-practices/).

| It was in `AGENTS.md` | It is in |
|---|---|
| the table of folders | the tree; what it does not say is in `docs/agents/working.md` and `docs/INDEX.md` |
| the links to the usage rules, and how to make them | `dependency-rules.md`, `docs/agents/generators.md` |
| the design's checks, the host, parallel work, a browser check, code to learn from, gaps | `docs/agents/working.md` |
| which Igniter task, Spark's steps (rules 12, 15, 16) | `docs/agents/generators.md` |
| the ways of gettext (rule 18) | `docs/agents/words.md` |
| the options of guarded_struct (rule 13) | `docs/agents/guarded-struct.md` |
| signals, temporal resources, hidden fields (rules 21, 25) | `docs/agents/ash.md` |
| the frame of telemetry and of helpers (rules 20, 24) | the skill, `references/telemetry.md` and `structure.md` |
| the models of our test kit | `docs/agents/testing.md` |
| the shape of a PR, labels, milestones, what ends a task | `docs/contracts.md` |
| the tracker, the triage labels, the domain pages | the table under "Read first" |

Not taken from the articles: a sandbox and cloud sessions (the work needs a local PostgreSQL, Chrome and the linked repos),
`CODEOWNERS` (one person merges), a hook that runs the gate when a session stops (it takes minutes; CI holds it), and a
sweep of the comments (rule 19: with the code they stand on).

## Decided

- Where the skill and `AGENTS.md` disagreed: `FRICTION.md`, 2026-12-22.
- Code that is no job runs a `system_` action under four conditions: `docs/agents/ash.md`.
- Mishka Automation's pattern with guarded_struct is the preferred one (owner, 2026-12-22): `AGENTS.md`, rule 13, and
  "Decide where a shape belongs" in `docs/agents/guarded-struct.md`. The lane `shape` changes the plain maps and adds the check.
- The plan and the handoffs are not held to the paths they name: one is about files to come, the other about its day.
- `develop/` is outside the check for private names until its sources are cleaned: an open row in `FRICTION.md`.

## Files for agents

Skill, guides, usage rules, friction and index: updated. Glossary, ADR and todo: not needed, no new word, no decision
about the code, no new gap of a page.

## Left for the owner

Three points of the approved list change what an agent is allowed to do or is told at its start. An agent does not change
its own limits, so they wait for the owner's hand:

- **`CLAUDE.md`**: the one line `@AGENTS.md`, so the rules are loaded in every session and not only when one opens the file.
- **`.claude/settings.json`**, `permissions`: `deny` for a forced push, a hard reset, `git clean`, dropping a stash,
  `mix hex.publish`, and an edit in `priv/repo/migrations/` or `priv/resource_snapshots/`; `ask` for `gh pr merge`.
- **`.claude/hooks/block-dangerous-git.sh`** refuses every `git push`, though work here goes to `master`. To let a plain one
  through, the pattern `git push` gives way to the forced spellings: `--force`, `-f`, `--force-with-lease` and `+<branch>`. The
  test in `agent_files_test.exs` holds those refused before and after.

Later: Matt Pocock's skills load twice, from the repo and from a plugin; the effort setting for Opus 5.6; protection of
the branch `master` of `mishka_cms`.

Not run yet: the start of the `verify` skill from fresh clones. It is written from the host's own README, `mix.exs` and seeds.
