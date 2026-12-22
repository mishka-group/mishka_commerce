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
| 2026-12-21 | The plan had `PluginRun` leave a switched-off plugin out of `Hook.call/3`; the installer cannot run a part of an event's plugins | `docs/plan/architecture.md` section 7 | decided (`PluginRun` walks the started plugins itself: ADR 0009, `test/mishka_commerce/plugin_run_test.exs`) |
| 2026-12-21 | The plan had the policy fragment give the master's create twin; the core's permission check reads `TenantFromSite` off the action, and only the resource knows what it accepts | `resources/__fragments/policies.ex` | decided (the fragment's moduledoc has the twin to copy; `MishkaCommerce.Test.TenantCase` runs every write against another store) |
| 2026-12-21 | A resource written after the last `mix ash.codegen` fails in its tests as an unknown column, far from the cause | `priv/repo/migrations` | check:`test/mishka_commerce_test.exs` ("each table is what its resource says") |
| 2026-12-21 | In a worktree whose siblings are links, two siblings ask for the same package by two paths, and `mix deps.get` refuses | `mix.exs` `mishka_dep/2` | decided (a sibling overrides; the Hex requirement stays plain) |
| 2026-12-21 | A plugin's refusal with no text was read as "go on", and a later plugin could drop an earlier refusal | `plugin_run.ex` | check:`test/mishka_commerce/plugin_run_test.exs` (every form of a refusal, a halt, a wrong answer) |
| 2026-12-21 | `Exception.format`, a stacktrace's arguments, a telemetry span's `reason` and the installer's own log of a raising hook can each hold the payload, so a buyer's email | `plugin_run.ex`, any log | check:`test/mishka_commerce/safe_failures_test.exs`; helper:`MishkaCommerce.Failure` |
| 2026-12-22 | The CMS stopped at boot (`Oban.Queues`, `already_started`): two extensions declared `mishka_pay_inbox`, the queue mishka_pay names, and the core's `BootHandler.extension_queues/2` keeps both | `mix.exs` `oban_queues` | open (core: count a queue two extensions declare once. Until then Commerce declares only its own, and lane 2.2 adds `mishka_pay_inbox` with the inbox, once the core does) |
| 2026-12-22 | A page test failed now and then: a section hears a change one message after its page, so one `render/1` can come between | `settings_test.exs` | skill rule (render once for each message the page sends itself before asserting: `settled/1` there) |
| 2026-12-22 | A plugin joins an event of the whole node, so every test of one was sync, each with a compile of the event | test kit | helper:`MishkaCommerce.Test.plug_in/2`, `answer/3`, `hear/2` (the plugin joins once a run, off for every store, and is on for the test's own store) |
| 2026-12-22 | A master made by the core's factory costs more with each master there is (134 queries at twenty): each new one is told to all of them | tests that make many people | helper:`MishkaCommerce.Test.actor/2` (writes the account and its permissions as rows) |
| 2026-12-22 | A setting saved in an async test is not in the cache after: the cache reads the row back in a process with no connection of the test | `SettingsState.refresh_key/2` in the core | decided (`docs/agents/testing.md`, "What is still not async"; the kit fills the cache) |
| 2026-12-22 | A site that turned right to left puts Arabic first, while the core's own sample pages of `site-b` are written in English | `MishkaCommerce.Dev.Samples` | decided (the design's languages come first and the site keeps its own after them; the pages are at `/:lang/...`, so they answer) |
| 2026-12-22 | Some sample buyers of the design had addresses at `example.jp` and its like, which anybody may register | design data | check:`test/mishka_commerce/dev/sample_data_test.exs`; the exporter writes `jp.example` |
| 2026-12-22 | `%__MODULE__{}` as an expression does not compile in the module that has the `guardedstruct` | guarded_struct | decided (call its `builder/1` there; a pattern is fine) |
| 2026-12-22 | gervaz's stock `:password` field writes the record's value into the page | gervaz `ui_adapters/tailwind.ex` | check:`test/mishka_commerce_web/form_templates/secrets_test.exs` (our adapter's box writes no value); open in gervaz |
| 2026-12-22 | AshEvents leaves a sensitive attribute out of an event's `data`, but not out of `changed_attributes`, where one the action set by itself is written | ash_events `action_wrapper_helpers.ex` | check:`test/mishka_commerce/seal_secrets_test.exs`; helper:`Resources.Changes.EventSecrets`; open upstream |
| 2026-12-22 | gervaz's Standard template has no rule for a field an Ash field policy forbids, and prints the struct | gervaz `form/templates/standard.ex` | helper:`FormTemplates.Gates`; check:`test/mishka_commerce_web/form_templates/gates_test.exs`; open in gervaz |
| 2026-12-22 | Ash sets `upsert?: true` in the context of every create as it runs, so a hook cannot tell an upsert from a create | ash `actions/create/create.ex` | decided (`SealSecrets` looks as the changeset is built: give `upsert?` to `for_create/4`, not to `Ash.create/2`) |
| 2026-12-22 | The error report of a page that crashes prints its state, and with it what was typed in a form | LiveView, any form with a secret | skill rule (a page with a secret form is `use Phoenix.LiveView, log: false`; the typed text of a `:password` field is plain until the save) |
| 2026-12-22 | A control in error has no `aria-invalid` and does not name its sentence; the sentence itself is read out as it comes | gervaz `field_wrapper/1` | open (gervaz) |
| 2026-12-22 | The key of a form's `defaults` is also taken as a field of that name | gervaz `defaults` | decided (name a list of choices `row_choices`, not `rows`) |
| 2026-12-22 | A save refused by the optimistic lock logs a warning, since `Ash.Error.Changes.StaleRecord` has no `AshPhoenix.FormData.Error` | ash_phoenix | open (harmless; the page says it in plain words) |
| 2026-12-22 | Dialyzer refuses `JS.t()` as the answer of a function that goes through the core's and gervaz's `JS` helpers (`contract_with_opaque`) | `.dialyzer_ignore.exs` stays empty | decided (such a function has a `@doc` and no `@spec`) |
