# Project setup

Mishka Commerce has its agent structure and an empty Elixir project at version 0.0.1. No feature is
built.

## Done

On `master`, 2026-12-21 (`git log` has the commits):

- The agent structure, adapted from Mishka Automation: `AGENTS.md`, `GLOSSARY.md`, `FRICTION.md`,
  `TODO.md`, `docs/`, `.claude/` (skills and the git guard hook), `.githooks/`.
- An empty Elixir project: the domain `MishkaCommerce` with no resources, `MishkaCommerce.Application`
  with an empty `plugins/0`, `MishkaCommerce.Repo`, the test host in `test/support/`, and `mix ci`.
- Apache-2.0 with REUSE, and the callers of the shared CI in `.github/workflows/`.

## Checks

- The docs: every relative link and named path was looked up.
- `mix ci`: every step passed locally on 2026-12-21 (2 tests). `reuse lint` passed.

## Guessed

The two open rows of 2026-12-21 in [FRICTION.md](../../FRICTION.md): the triage labels, and how the
plan's place names fit the core's `PageParts`.

## Next

Stage C0, the skeleton (#4). Its steps on the agent structure, the licence and CI are begun here; check
each against the issue before ticking it. `usage_rules` is not in `mix.exs` yet. The needs #19 to #22
still have to be filed in the repos they belong to.

## Questions for the owner

- Should the four missing triage labels be made?
- The six open questions of the plan (#1, "Open with the owner").
