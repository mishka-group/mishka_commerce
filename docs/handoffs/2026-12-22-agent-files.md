# Files for agents

The rules, the guides and the rules for who builds on Commerce are complete for what is on `master`, and a test holds them.

## Done

- **`AGENTS.md`** says the order: the `mishka-code-design` skill, the hard rules, the area's guide, the issue. The rules
  keep their numbers. What only some tasks need moved to `docs/agents/working.md`, `words.md` and `generators.md`.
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

## Questions for the owner

None.
