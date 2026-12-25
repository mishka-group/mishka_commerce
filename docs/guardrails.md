# Guardrails

How this project keeps written code honest. The full gate is `mix ci` (it runs in the test env);
CI runs the same steps as separate jobs through the shared Mishka workflow
(`.github/workflows/ci.yml`, see `.claude/skills/mishka-ci/`).

One-time per clone: `git config core.hooksPath .githooks`.

| Step | Tool | Catches |
|---|---|---|
| Dangerous git | `.claude/hooks/block-dangerous-git.sh` | push, hard reset, clean, forced branch delete by an agent. It matches text, so another spelling or a script gets past it: the rule is what holds. `agent_files_test.exs` runs it |
| Not to be undone | `permissions` in `.claude/settings.json` | a forced push, a lost stash, a Hex release, and an edit of a generated migration or snapshot are refused; a merge of a PR asks. It matches the text of a command, so it is a net and not a wall |
| Push hook | `.githooks/pre-push` | says how far the branch is behind `master`, and that code changed with no test; it never stops a push |
| Commit hook | `.githooks/pre-commit`: `mix format --check-formatted` and `mix credo --strict` on staged files | style and smells before they are committed |
| Design | `node test.mjs smoke` in `develop/mishka_commerce_design/kit2` | a design control that does nothing or throws |
| Design rules | `node test.mjs static` there, after `python3 build.py` | the canvas template rules |
| Design, deep | `node check.mjs [Board ...]` there | wording, money of another store, a frame too short, Cancel and Undo, shared numbers that differ |
| Audit | `mix hex.audit`, `mix deps.audit`, `mix deps.unlock --check-unused` | retired or vulnerable packages, unused locks |
| Compile | `mix compile --warnings-as-errors` | every warning |
| Format | `mix format --check-formatted` | style drift |
| Spark DSL | `mix spark.formatter --check`, `mix spark.cheat_sheets --check` (not run yet: this repo defines no DSL extension) | stale `locals_without_parens`, stale DSL cheat sheets |
| Lint | `mix credo --strict` (with `ex_slop` and `jump_credo_checks`, `.credo.exs`) | bugs, smells, patterns written by habit |
| Patterns | `mix mishka_commerce.credence` (`test/support/mix/tasks/`) | code that works but is written the slow or roundabout way |
| Authorizers | `mix mishka_commerce.authorizers` (`test/support/mix/tasks/`) | a resource, or an action of one, that no policy guards |
| Security | `mix sobelow --config` (`.sobelow-conf`) | unsafe code and config |
| Types | `mix dialyzer` (exceptions in `.dialyzer_ignore.exs`, each with its reason) | wrong shapes |
| Copies | `mix ex_dna --max-clones 0` | copied code |
| Tests | `mix test --warnings-as-errors` | behaviour |
| Licenses | `reuse lint` (`REUSE.toml`; the REUSE workflow runs it by hand from Actions) | a file with no SPDX header or entry |

## Project checks

Rules no general tool knows become tests here. A `FRICTION.md` row seen twice becomes one.

| Check | Where | What it will catch |
|---|---|---|
| One store never sees another | `test/mishka_commerce/tenant_test.exs`, with `MishkaCommerce.Test.TenantCase` | a read, a count or a get that answers a row of another store; a create or update that names another store's record; a master who does not see both through All stores |
| No answer tells a visitor what is hidden | `test/mishka_commerce/visitor_leaks_test.exs`, with `MishkaCommerce.Test.VisitorLeaks` | in every resource a visitor's or a buyer's read reaches: a relationship to hidden fields that can be filtered or sorted through; a hidden or sensitive field that can be asked about; a field only a `select` keeps back; a public aggregate over rows that person may not read. A visitor's filters and sorts, JSON:API's too, are sent and must be refused |
| Every resource has its authorizer | `test/mishka_commerce/authorizers_test.exs`, and the step of `mix ci` | a resource with no policies |
| The schema is what the resources say | `test/mishka_commerce_test.exs` | a table or a column that drifted from its resource |
| A failure is written down with nothing of a buyer | `test/mishka_commerce/safe_failures_test.exs` | an exception's message or an `inspect` in a log, outside `MishkaCommerce.Failure` |
| A plugin runs only through `PluginRun` | the same file | a `Hook.call` on a `commerce:*` event, or on a computed name |
| A map with known keys is a guarded_struct | `test/mishka_commerce/code_design_test.exs` | an attribute of type `:map` that no `guardedstruct` checks, and a `defstruct`, outside the exceptions named there |
| The code follows the design skill | the same file | a telemetry event outside `[:mishka_cms, :commerce_<area>]`; `PluginRun.ask` or `tell` outside the shared `Ask` and `Tell`; `Ecto.Query` or `authorize?: false` in `mishka_commerce_web`; a new comment above a `defp` (`code_design_left.txt` counts the old ones, and only gets shorter) |
| An amount is checked, rounded once and never lost | the same file, and `test/mishka_commerce/amount_test.exs` | `a - b` of two amounts in an expression, which is nothing in memory; a field of ash_money's own type in place of `MishkaCommerce.Amount`; `Money.round` outside it; two amounts compared as structs; `Money.new/2` given text |
| The style of the design skill | `test/credo/`, in `mix credo --strict` | a pipeline inside a tuple; a comment inside a list or a map; a `case` on true and false; a counted `render_async` in a page test |
| The files for agents are true | `test/mishka_commerce/agent_files_test.exs` | a page under `docs/` nobody can reach from `docs/INDEX.md`; an ADR with no line in the list, or a number used twice; a link or a path that points nowhere; an area with code and no guide; an event, a place or a plugin contract that the usage rules leave out, or mark "now" or "not yet" against the code; an example in them that no test runs; a private package's name; a hard rule whose number is gone; `AGENTS.md` over 300 lines; the usage rules of a dependency listed twice; no `REVIEW.md` or `verify` skill; a file such as `CLAUDE.md` that does not lead to `AGENTS.md` |
| Every table and form is mishka_gervaz's | `test/mishka_commerce_web/no_hand_markup_test.exs` | a `<table>`, `<form>`, `<.form>` or `<input>` written by hand outside this repo's gervaz adapter, templates and field types |
| Every page mounts gervaz | `test/mishka_commerce_web/routes_test.exs` | an admin route whose page has no gervaz table or form and does not say why |
| A table shows and runs no more than gervaz allows | `test/mishka_commerce_web/templates/gate_test.exs` | a column, filter, action or field shown to who may not see it; a hidden action run by an event sent by hand; a grid cell saved in another store; a table without the gate |
