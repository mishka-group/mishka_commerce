# Friction log

A row for every guess, or every missing tool to see the real result. **Rows are never deleted**:
closing a row fills the last column with what catches it now, one of:

- `check:<name>`: a step in `mix ci`, a CI job, or a test
- `skill rule`: written in `AGENTS.md` or a skill
- `helper:<name>`: a test helper (its doc says what it does not prove)
- `decided`: a design choice, written where the code is
- `open`: nothing yet. An `open` row seen twice must become a `check`.

Rows marked "carried over" were found in Mishka Automation on this machine and are true of any Mishka
extension; their date is the day they were first seen.

| Date | What was missing or guessed | Where | How it is caught now |
|---|---|---|---|
| 2026-11-30 | Carried over: where the translations of a private extension's words live. `mix mishka_cms_core.gettext.extensions` would write them into the core's public `.pot` files | gettext | open (owner decides) |
| 2026-11-30 | Carried over: Hex refused every call on this machine (`Failed to exchange API key for OAuth token`) | local Hex setup | open (owner: `mix hex.user auth`; until then `HEX_OFFLINE=1`, or an empty `HEX_HOME` for `deps.get`) |
| 2026-11-30 | Carried over: Chrome cannot reach a server started inside the agent's sandbox | browser checks | skill rule (AGENTS.md "Testing": the owner starts the server, or it runs outside the sandbox) |
| 2026-12-05 | Carried over: the host page ran old JS hooks (console "unknown hook found"): a bun package was never installed and esbuild stalled without a word | host `assets/`, `priv/static/assets/js/app.js` | skill rule (after pulling JS: `cd assets && bun install --frozen-lockfile`, `mix esbuild mishka_cms`, then check that the served `app.js` holds the new code) |
| 2026-12-05 | Carried over: a fresh clone's tests failed for missing migrations, which are gitignored and generated | `priv/repo/migrations` | skill rule (`MIX_ENV=test mix ash.codegen setup` first; CI runs `mix ash.codegen ci`; the host uses `mix dev_reset`) |
| 2026-12-05 | Carried over: two suites on one test database failed with a duplicate table | test database | skill rule (each clone runs with its own `MIX_TEST_PARTITION`) |
| 2026-12-05 | Carried over: localhost answered 431, since sign-in cookies are shared by every localhost port and piled up | browser | decided (agents use `127.0.0.1` in their own browser; the owner's links say `localhost`) |
| 2026-12-05 | Carried over: an agent finished with fixes still uncommitted in its clone | agent clones | skill rule (AGENTS.md "Working in parallel": done means committed and pushed) |
| 2026-12-09 | Carried over: a test failed once while other agents recompiled the same checkout's `_build` | shared `_build` | skill rule (AGENTS.md "Working in parallel": each agent in its own worktree) |
| 2026-12-12 | Carried over: `mix format` with no `MIX_ENV`, and the commit hook that runs it, compiled a whole `_build/dev` in a fresh worktree, minutes long | `.githooks/pre-commit`, worktrees | open (run `MIX_ENV=test mix format` by hand; make the first commit of a worktree in the background) |
| 2026-12-13 | Carried over: a setting saved in the settings memory stayed set in the next test, since the sandbox's rollback does not touch it | tests that save a setting | skill rule (such a test clears its setting in `on_exit`) |
| 2026-12-15 | Carried over: a checkout whose gitignored migrations hold two `setup` migrations from earlier runs cannot run `ash.setup` | `priv/repo/migrations` | decided (test in a fresh worktree with its own `MIX_TEST_PARTITION` and a new `mix ash.codegen ci`; never edit a migration) |
| 2026-12-18 | Carried over: the host's code reloader does not recompile a path dependency, so an Elixir change in an extension shows only after a server restart | host `config/dev.exs` | open (restart the server once to check it live) |
| 2026-12-20 | Carried over: a new route answered 404 on the host until `mix compile --force` | core `extension_routes/1` | decided (fixed in mishka_cms_core#228, `65bb81ca`; with an older core run `mix compile --force`) |
| 2026-12-21 | The triage labels `needs-triage`, `needs-info`, `ready-for-agent` and `ready-for-human` do not exist on the tracker (only `wontfix`) | GitHub labels, `docs/agents/triage-labels.md` | open (owner: make them, or drop them from the docs) |
| 2026-12-21 | The plan names each place on a page `commerce:<page>:<place>`, and the core draws plugin parts through `PageParts` on one event, `dashboard:page_parts`; how the two fit is not written anywhere | `docs/agents/admin-pages.md`, #3, #4 | decided (`docs/adr/0001-places-are-page-parts-lists-are-plugin-kinds.md`: a place is a core page part reached through `MishkaCommerce.Events.place/1`; a list is a plugin kind) |
