# Mishka Commerce: agent rules

`mishka_commerce` is a Mishka CMS extension: a shop inside the CMS, one install with many stores,
each store a site with its own products, orders, buyers and payment providers. It is built like
`mishka_blog` and `mishka_document`: plugin-only, wired through Mishka Installer, with its own Ash
domain and admin pages. No feature code goes into `mishka_cms_core`. The plan is in GitHub issues,
the design in `develop/`, the code in `lib/`.

## Read first

1. **The `mishka-code-design` skill** (`.claude/skills/mishka-code-design/`), for every change, even a
   small one: `SKILL.md`, then the reference of what you touch.
2. **The hard rules** below.
3. **The guide of the area you change**, in `docs/agents/`: `catalogue.md`, `buyers.md`, `stock.md`,
   `store.md`, `tables-and-forms.md`, `test-kit.md`, `events-and-plugins.md`. `docs/INDEX.md` lists every
   page, with the decisions (`docs/adr/README.md`) and the handoffs by area.
4. **The page's issue** (#23 to #69) and #3, what every page shares. The plan is #1, its stages #4 to #18, what
   other repos add #19 to #22. A page issue wins over the design.

**When the skill and this file disagree, follow the skill** and write the two lines in `FRICTION.md`, so one of
them is put right. One thing stands over the skill: a decision here that names the owner and a date.

Read these when the task gets there:

| Before you | Read |
|---|---|
| start a clone, a server, a browser check, or end a task | `docs/agents/working.md` |
| write a word a person reads | `docs/agents/words.md` |
| add a dependency, a resource, a mix task, a macro or a DSL | `docs/agents/generators.md` |
| add a page, a route, a menu entry or a hook | `docs/agents/extension-wiring.md`, then `docs/agents/admin-pages.md` |
| design data, a rule, a reaction or a job | `docs/agents/ash.md`, `docs/agents/guarded-struct.md` |
| write a test | `docs/agents/test-kit.md`, then `docs/agents/testing.md` |
| fire or add an event, or a plugin kind | `docs/agents/events-and-plugins.md`, `usage-rules/events.md` |
| commit, open an issue, hand over | `docs/contracts.md` |
| touch a UI kit component | the usage rules of [Mishka Chelekom](https://github.com/mishka-group/mishka_chelekom/blob/master/usage-rules.md) |
| change the shared CI or release a package | `.claude/skills/mishka-ci/`, `.claude/skills/mishka-release/` |

Mishka CMS is the platform this runs on: read the host's `AGENTS.md`, `FRICTION.md` and `docs/`
(`mishka-group/mishka_cms`) before designing anything. Where they and this file disagree, ask.

## Layout

| Path | Holds |
|---|---|
| `develop/mishka_commerce_design/` | the clickable design: `site/` (open `site/index.html`), `kit2/` (its sources and checks), `plan/` (the issue bodies as they were filed). Read its `README.md` first |
| `lib/mishka_commerce/<area>/`, `lib/mishka_commerce_web/` | the domain `MishkaCommerce` by area, and its admin pages. Built: `store`, `catalogue`, `stock`, `buyers`; an area with only `area.ex` and `domain.ex` waits for its lane (`docs/plan/build-order.md`) |
| `lib/mishka_commerce/test/`, `test/`, `dev/`, `config/` | the test kit we ship, the suite, the page of our pieces, their settings |
| `usage-rules.md`, `usage-rules/` | the rules for who builds on Commerce, shipped in the package |
| `docs/` | the handbook: contracts, guardrails, ADRs, the plan, the guides for agents, handoffs, and `artifacts/` (illustrated guides, one folder per slug) |
| `.githooks/` | the commit hook |
| `.claude/skills/` | Mishka skills (code design, CI, release) and Matt Pocock's engineering skills (MIT) |
| `.claude/hooks/` | the hook that blocks dangerous git commands |

## Where a change goes

Commerce is built across several repos. Put each fix in the repo that owns the behaviour. Work in this
repo is committed and pushed to `master`, with no PR (owner, 2026-12-21; this stands over the skill's "one open PR
per repo"). A fix in any other repo goes on that repo's one open PR, or on one new branch, pushed with its PR, when
none is open; the owner merges it:

| The fix is in | Repo |
|---|---|
| products, stock, carts, orders, returns, customers, discounts, Commerce pages | this repo |
| payment providers, checkout, refunds, webhooks, tax, payouts | `mishka_pay` (#21) |
| workflows and everything AI | `mishka_automation` (#22) |
| the page builder that edits the shop pages | `mishka_cms_builder` |
| tenants, accounts, dashboard, notices, mail, shared helpers | `mishka_cms_core` (#20) |
| events, hooks, plugin registration and order | `mishka_installer` |
| a gervaz form, table or field that cannot do the job | `mishka_gervaz` (#19; a fix there, never a copy here) |
| host wiring, JS bundling, dev config | `mishka_cms` |

When a fix needs another package's new release, that package is released first. An issue in a public repo
names nothing private.

## Run it

- The gate: `mix ci` (every step is in `docs/guardrails.md`). Every step passes before a push.
- Once per clone: `git config core.hooksPath .githooks` (format and credo on staged Elixir files).
- The owner's checkouts, port 4040 and the `mishka_cms_dev` database are the owner's test bench: agents read
  them only. Each agent works in its own clone or worktree, with its own port, database (`DB_NAME`) and
  `MIX_TEST_PARTITION`.
- Every link given to the owner uses `http://localhost:<port>`, never `127.0.0.1`.
- A task is done when everything it made is committed and pushed. A worktree is removed only after its commits are
  proven to be there.

How to do each, with the design's checks and a browser check on the host: `docs/agents/working.md`.

## Dependencies' usage rules

Before using a library, read its usage rules. `usage_rules` (dev only) links them at the end
of this file, from the `usage_rules:` entry of `mix.exs`. After a dependency is added or raised, run
`MIX_ENV=dev mix usage_rules.sync --yes` and commit the links; what is written by hand above them stays.

## Tenants

The words are in `GLOSSARY.md` (Site, Master user, Site user, Global record), the same as the host's.

- A **store is a site**: every product, order, customer, discount, key and setting belongs to one site
  and carries `site_id`.
- A **master user** (no `site_id`) reaches every site, limited by its permissions; a full dashboard
  admin can do everything.
- A **site user** reads and writes only its own site: passing another site's tenant or naming another
  site reads nothing.
- A **global record** (no `site_id`) is seen by every site next to its own rows and written only by a
  master user. The plan has no global record in Commerce: every row belongs to one store.
- A plugin, a job, an import or an API call always acts with the acting user's site and permissions,
  never more.

## Hard rules

> **🛑 MIGRATIONS AND RESOURCE SNAPSHOTS ARE NEVER WRITTEN OR EDITED BY HAND.**
> **Every migration and every snapshot is created or changed only by `mix ash.codegen <name>`**
> (after the resource changes), and run with `mix ash.migrate` / `mix ash.setup`.
> **An agent never creates a file in `priv/repo/migrations/` or `priv/resource_snapshots/`, never
> edits one, never deletes one, and never "fixes" a generated one.** When the generated migration
> looks wrong, change the resource and run `mix ash.codegen` again; when that cannot fix it, stop
> and ask the owner. In this repo those folders are only the suite's database, made from the
> resources and gitignored.

1. **Think before coding**: state your assumptions; when a request can be read more than one way,
   ask instead of guessing; push back with reasons.
2. **Simplicity first**: no unrequested features, abstractions or configurability; if 200 lines could
   be 50, rewrite. Never cut validation, security or error handling to get there.
3. **Reuse before you write, mishka_cms_core first**: mishka_cms_core is in every Mishka project
   and already has most helpers an extension needs (permissions and their checks, tenant and site
   checks, the admin site pick, settings, activity, notifications, install and provision, test
   factories and boot, gettext, the admin UI adapter and components). Search it (`deps/mishka_cms_core`,
   or the checkout in the CMS's `__extensions/`) before writing any helper, and use what it has; when it lacks a
   generic one, add it there, not here. Then Ash, AshOban,
   mishka_installer events, mishka_gervaz, guarded_struct, mishka_pay, and `Phoenix.LiveView.JS`
   before a JS hook.
4. **Ash for everything**: data, rules and work live in Ash resources and actions (validations,
   changes, preparations, policies, calculations, aggregates, AshOban triggers). No Ecto query, no
   context module and no business logic in a LiveView when Ash can say it.
5. **Plugin-based everywhere**: a carrier, a rate, an order step, a discount kind, a report, an
   import format or a card on a page is a plugin on a Mishka Installer event, and every place another
   package may want to extend fires an event. Commerce stays small: a warehouse system, a point of
   sale, a marketplace, a tax engine or an AI of its own never goes into it (#1).
6. **mishka_gervaz for every table and every form, no exception** (owner, 2026-12-21): declare them in
   the resource's DSL. No hand-written `<table>`, `<form>`, `<.form>` or input exists on any page. When the
   stock look or shape cannot draw what the design shows, the answer is a custom one **inside this repo**,
   still run by gervaz: a UI adapter (`MishkaGervaz.Behaviours.UIAdapter`), a table template
   (`use MishkaGervaz.Table.Behaviours.Template`), a form template or a field type. Never a page of its
   own markup. Before declaring one, read how mishka_automation, mishka_blog, mishka_document and
   mishka_cms_core's runtime do the same kind (the table in `docs/agents/working.md`, "Learn from the existing code") and follow
   that shape: same sections, options, master and site handling, names. What gervaz itself cannot do and
   several extensions need goes into gervaz, on its one branch (#19). A test fails on a hand-written
   table or form in `lib/` (`docs/guardrails.md`).
7. **Performance and safety first**: no `rescue`, `try` or `catch` on a path many users hit unless
   nothing else works; count the queries a change adds.
8. **Local-only stays local**: an extension linked for development, and its config lines, are never
   committed.
9. **Newest versions**: every dependency at its newest release.
10. **Private stays private**: Mishka Commerce is private today and will be open source, so write every file,
    issue and commit as if it were public. A sibling extension in
    `__extensions/` that is not public on GitHub (check with `gh repo view`) is private: take its
    patterns, never its names, code, text, data or details, into this repo, its issues or commits.
    Mishka Automation is the exception (owner, 2026-12-21): it will be public, so its names, files and
    patterns may be cited here and stay cited. In code it is still only an optional dependency (#22).
11. **No secrets** in files, issues, commits or chat. A store's provider keys are sealed
    in its settings and handed to mishka_pay (#6).
    **Nothing of a buyer is written down when code fails**: a failure is logged with
    `MishkaCommerce.Failure`, never with `Exception.format`, `Exception.message` or an `inspect` of a
    value; the same goes for telemetry metadata and the text a page shows about a plugin.
12. **Generate with Igniter, never by hand or with plain mix**: every project, dependency, resource,
    domain, migration and install step comes from an Igniter task, never `mix new`, `mix phx.new` alone or a hand
    edit of `mix.exs`. **Every mix command we ship is an `Igniter.Mix.Task`** (owner, 2026-12-21), never a bare
    `Mix.Task`; only a check that writes no file, such as a Credo or CI task, may be one, and it says why. Edit
    what the task wrote; never write a migration or a snapshot yourself. The task for each, and what to read
    before writing Igniter code: `docs/agents/generators.md`.
13. **guarded_struct for every shape, in its advanced form**: every struct and map-shaped value, inside
    an Ash resource (`GuardedStruct.AshResource`, `auto_wire true`) or outside it, is a
    guarded_struct; never `defstruct`, a hand-made `new/1` or several small modules for one shape.
    **The pattern of Mishka Automation with guarded_struct is always the preferred one** (owner,
    2026-12-22): one nested shape made through `builder/1` in place of several small struct modules, so
    files go away.
    Nest with `sub_field`, `structs: true` and `conditional_field` instead of two or four related
    structs; use `derives:`, `auto:`, `from:`, `on:`, `domain:`, `authorized_fields:`,
    `dynamic_field` and `main_validator` before writing code. Read `docs/agents/guarded-struct.md`
    and the package's usage rules before declaring data.
14. **Read the newest docs first**: before writing Elixir, Phoenix, LiveView, Ash or any extension
    code, read the docs of the version in `mix.lock` (its usage rules,
    `mix usage_rules.search_docs <query> -p <package>`, hexdocs.pm). Never write an API from memory.
15. **Spark DSLs are kept current before every commit.** This repo defines no DSL extension of its own yet (its
    plugin kinds are contracts of guarded_struct's). The commit that adds one also adds the formatter, cheat sheet
    and doc link steps of `docs/agents/generators.md` to `mix ci`.

16. **Every macro is a Spark DSL, an Ash extension when it can be** (owner, 2026-12-21: in every place that
    needs one): a DSL, a `use` that writes code
    or any `defmacro` that declares something is built with Spark (`Spark.Dsl`,
    `Spark.Dsl.Extension`: sections, entities, transformers, verifiers, an `Info` module), never
    hand-written macros. When it configures a resource or a domain, make it an Ash extension
    (`extensions: [...]`), as `GuardedStruct.AshResource` and `MishkaGervaz.Resource` are. Plain
    `defmacro` stays only where Spark has no place (an `ExUnit.CaseTemplate`, a one-line guard).
    Then rule 15 applies.

<!-- REUSE-IgnoreStart -->
17. **Apache-2.0 and REUSE**: the code is Apache-2.0 (`LICENSE`). Every new source file starts with
    its SPDX header (`SPDX-FileCopyrightText: 2026 Mishka Group contributors <…/mishka_commerce/
    graphs/contributors>` and `SPDX-License-Identifier: Apache-2.0`, as in `mix.exs`); a file that
    cannot carry one is listed in `REUSE.toml`. `reuse lint` passes before a push. `CHANGELOG.md` says only
    `- Initial version` under 0.0.1; from 0.0.2 on, every change a user sees gets a line.
<!-- REUSE-IgnoreEnd -->

18. **Every word a person reads goes through gettext, the CMS's way**: the backend is the core's,
    `MishkaCmsCore.Gettext`; this repo has no backend and no `priv/gettext` of its own. No literal string in a
    template, a flash or a notice, and never `inspect/1` or an exception's text for a refusal: it is a translated
    sentence. Messages are MessageFormat 2; text that is stored or leaves a page is
    `MishkaCmsCore.Localized.plain/3`; a permission name is written whole. While this repo is private its path is
    never given to the core's collector of messages, which writes public files; how its translations ship is the
    owner's decision (`FRICTION.md`). The way for each kind of text: `docs/agents/words.md`.

19. **The code style is the `mishka-code-design` skill, always**: load
    `.claude/skills/mishka-code-design/` (its `SKILL.md` and the reference for the area: `ash.md`,
    `plugins-and-ui.md`, `structure.md`, `processes.md`, `telemetry.md`, `testing.md`, `refactor.md`,
    `workflow.md`) before writing or changing any Elixir here, even a small fix. No comment stands inside a
    function, a list or above a `defp`: a name or a `@doc` says it. It is a copy of the shared skill; when a
    newer copy lands in any public Mishka repo, bring it here in its own commit.

20. **Telemetry wherever it helps, the mishka_installer way**: every step a person or an operator
    may want to watch, count or alert on emits a `:telemetry` event, so they can build their own
    tools on it (a dashboard, an alert, an audit, a test that waits on it): a span for work that
    takes time (a job, a request, a checkout, an import), an event for a moment (an order placed, a
    plugin refused, a limit reached). Names are `[:mishka_cms, :commerce_<area>, …]`
    (`mishka-code-design` skill, `references/telemetry.md`); metadata names the subject and the
    cause, never a secret, a body or personal data; every event is listed under "Telemetry" in
    the moduledoc of the module that emits it, and a test attaches to it. A new feature without
    its events is not finished.
21. **The Ash ecosystem first, checked deeply in the newest docs**: before designing data, rules,
    reactions, history or jobs, read the newest Ash docs on hexdocs (Ash, AshPostgres, AshOban,
    AshPaperTrail, AshArchival, AshStateMachine, AshEvents…) and the Ash blog
    (<https://ash-hq.org/blog>): new features land there first. Use what the ecosystem offers
    before writing it, and write down in `docs/agents/ash.md` why when it does not fit (with the
    date and the version). This repo is always multi-tenant (`site_id`, attribute strategy)
    and event-based, and its log is AshEvents (#1), so the ecosystem pieces for those come first.
    In particular:
    - **Signals** (Ash 3.36+, `Ash.Signals`, `emit` / `signals_in`, `AshOban.Signals` delivery):
      a resource reacting to another resource's action is a signal, not an `after_action` hook
      that calls the other domain. Inline delivery runs in the emitter's transaction and rolls back
      with it; `AshOban.Signals` delivery runs after commit, as a job that retries. A notifier is
      only for at-most-once effects after commit (PubSub). Another extension still extends us
      through mishka_installer events, never our signals.
    - **Temporal resources** (Ash, experimental; `temporal do … end`, `as_of`): the first choice
      for "the state at a past time" and "a change that takes effect later", before AshPaperTrail,
      AshEvents or event sourcing. The CMS, its CI and this repo run on **PostgreSQL 18+**, which
      they need. A temporal read is one instant: it cannot list a record's history, so a page
      that lists past states keeps its own rows. See `docs/agents/ash.md`.
22. **Ash's newest features are re-checked at every Ash bump**: when `mix.lock` moves Ash or an
    Ash extension, read its CHANGELOG and the blog since the last version, and update
    `docs/agents/ash.md` with what we now use or why we do not yet.

23. **Read the library's source before writing a helper for it**: before any helper, wrapper,
    query, worker, check or plugin around a library (Oban, Ash and its extensions, Phoenix,
    LiveView, Req, mishka_pay…), read that library's own code in `deps/<pkg>` (and its companions: Oban Web
    and Oban's plugins for Oban, the Ash extensions and their guides for Ash) for a function,
    plugin or pattern that already does it. When it exists, call it. When it does not, take the
    idea and the shape from how they solved the nearest problem, so ours reads like theirs. The
    commit or the handoff names what you checked (`deps/oban/lib/oban/...`).
24. **One copy of each helper, in the closest folder of its callers**: a function written the same way in two
    modules moves to `_helpers.ex` of the closest folder that holds every caller (`lib/mishka_commerce/buyers/_helpers.ex`
    → `MishkaCommerce.Buyers.Helpers`), and once that holds two topics or passes about 150 lines, to
    `__helpers/<topic>.ex` in its place (`lib/mishka_commerce/__helpers/secret.ex` → `MishkaCommerce.Helpers.Secret`, for
    the whole project). A folder has one or the other, never both. Pure functions with `@doc`, `@spec` and a test
    at the mirrored path; the full rules are in the skill, `references/structure.md`.
25. **Every store is isolated by `site_id`** (#1): attribute multitenancy on a private `site_id`,
    given to a resource by one policy fragment per permission area. A master reads All stores through
    `:master_read` and changes one store; every form works for a master (with a store choice) and for
    a store admin. The tenant test covers a resource from its first commit. A store's keys are never
    used for another.
    **What a visitor is not shown, no answer tells.** A filter or a sort on a hidden field gives its
    value away, and Ash does not hold one that goes through a relationship to the field policies at
    its end. So on a resource with a `public_` or `my_` read, or reached from one: a field that is not
    for everybody has a field policy, `filterable? false` and `sortable? false` (leaving it out of a
    `select` hides nothing); a relationship to a resource with such fields is private, or has the same
    two; a public aggregate counts only rows that person may read. A page of the admin's that filters
    on such a field uses a private calculation with an argument, as `Product.found_by` does.
    `test/mishka_commerce/visitor_leaks_test.exs` walks every resource; an exception is named there
    with its reason.
26. **Event names follow one rule** and are written once, in `MishkaCommerce.Events`:
    `commerce:<page>:<place>` is a place on a page a plugin fills, `commerce:<record>:before_<verb>`
    runs before Commerce does something and its answer is read, and a past tense
    (`commerce:order:placed`) tells what happened, nothing is read back. A `before_` point that cannot
    run, raises or runs out of time refuses the action: a failing plugin is never the same as no
    plugin. A plugin that is off leaves no part on any page.
27. **Payments and money** (#1): payments go only through `mishka_pay`, with keys per store in a test
    and a live set. Tax is the provider's tax service. An amount is an integer in minor units with its
    currency, never a float.
28. **A final action has no Undo**: a refund, an email sent, a label bought, an erase, a merge of two
    customers, a declined return, store credit changed by hand, a key revoked. Its confirm says "This
    cannot be taken back.", and its toast offers no Undo. A change that can be taken back has an
    Undo, and that Undo takes back only its own change.
29. **AI only through Mishka Automation** (#22): Commerce names a job (`commerce.product_text`) and
    gets back a draft that a person accepts; it never names a model and never lets one change a
    record. Automation is an optional dependency: Commerce compiles and runs without it, and where it
    is off for a store nothing of it shows.
30. **Use what the CMS has** (#1): the log is Activity, notices go through
    `MishkaCmsCore.Notify.deliver/2`, emails through `MishkaCmsCore.Mail`, the Overview cards are
    `MishkaCmsCore.Dashboard.Widget` widgets, people and permissions are the CMS's. A public page is
    kit components on an installer-made CMS page, never a public LiveView.

## Planning

The plan is issues in this repository: the plan (#1), its stages and pages, and the research as
comments on #2. Read the
open issues before starting, and name them in commits and PRs (`Fixes #N`, `Part of #N`).

## The loop

1. Before acting, read the state as text: the server log, page text, the browser console. Not
   screenshots first.
2. After acting, prove it independently: a test written from the requirement that goes red with the
   fix taken out and green with it back, or a review by someone who is not the author (`/code-review`).
   When a result surprises you, re-check your own steps first; suspect the tool or the browser last.
3. Every guess or missing tool is a row in `FRICTION.md`.
4. A stage ends with no `open` row in `FRICTION.md`: each one closed as a check, a rule, a helper or
   a decision.

## Testing

- A feature comes with the test structure that helps build it: its verbs in the test kit
  (`lib/mishka_commerce/test/`), a contract case per plugin kind, stand-ins for outside services, and `Igniter.Test`
  for every mix task. `docs/agents/test-kit.md` is what there is; `docs/agents/testing.md` is why, and how to add to it.
- No sleeps, retries or longer timeouts: wait on messages and telemetry. `async: true` unless the test changes
  something every test sees. While working run only the tests a change touches, with `--slowest 10`; a slow test is
  found, its cause named and refactored before the commit.
- **"e2e" means the owner's Chrome, not Playwright**: use the page as a person would, in the owner's own Chrome.
  How, with which accounts, and what to report: `docs/agents/working.md`, "A browser check".
- **The truth test**: a payment stage is called done only after its flow ran once against the provider's sandbox (#1).
- When a page hangs, a job stalls or a test waits on a message that never comes, watch the running node before
  guessing: `docs/agents/insider.md`.

## Commits and pull requests

The exact shapes are in `docs/contracts.md`.

- Every issue and PR gets the existing labels and its version's milestone, and a blocking issue is
  set as a GitHub dependency too (`docs/contracts.md`, "Labels, milestones and what blocks what").
- Here, a task is commits on `master`, pushed once `mix ci` passes (owner, 2026-12-21). In any other
  repo it is commits on the repo's one open PR. Commits are `type(scope): what the code now does`,
  staged by path; never amend, force-push or rebase what is pushed.
- A PR body is short, for the tester: `## 👀 At a glance` (a Mermaid diagram with emojis), one row
  per problem (**Before**, **Now**, **Test it**), the change shown small where it helps, one checks
  line, and `Fixes #N` (or `Part of #N`).
- Only the owner merges, releases or deploys.

## Known gaps

A gap is a limit, a missing piece or a TODO written anywhere. The commit that writes one adds its `TODO.md` line with
the GitHub issue's link; the commit that fixes it removes the line and updates every place that names it. The
steps, and the check before a task ends: `docs/agents/working.md`.

## Task end

A landing is done when its list is done (`docs/contracts.md`, "Landing"): the skill followed, and the area's guide,
usage rules, glossary, ADR, `FRICTION.md`, `TODO.md`, `docs/INDEX.md` updated or named as not needed. Then the commits,
the check results, the guesses (rows in `FRICTION.md`), what is left, and a handoff
`docs/handoffs/YYYY-MM-DD-<task-slug>.md` written with the `writing-for-agents` skill. There is no
root handoff file: the newest file in `docs/handoffs/` is the handoff.

Before the handoff: CI green on the last pushed commit, nothing unpushed, and every
clone clean and pushed.

## Agent skills

### Issue tracker
Issues live in GitHub Issues of `mishka-group/mishka_commerce`. See `docs/agents/issue-tracker.md`.

### Triage labels
They are not on the tracker yet. See `docs/agents/triage-labels.md`.

### Domain docs
Single-context. See `docs/agents/domain.md`.

<!-- usage-rules-start -->
<!-- usage_rules-start -->
## usage_rules usage
_A config-driven dev tool for Elixir projects to manage AGENTS.md files and agent skills from dependencies_

[usage_rules usage rules](deps/usage_rules/usage-rules.md)
<!-- usage_rules-end -->
<!-- usage_rules:elixir-start -->
## usage_rules:elixir usage
[usage_rules:elixir usage rules](deps/usage_rules/usage-rules/elixir.md)
<!-- usage_rules:elixir-end -->
<!-- usage_rules-start -->
## usage_rules usage
_A config-driven dev tool for Elixir projects to manage AGENTS.md files and agent skills from dependencies_

[usage_rules usage rules](deps/usage_rules/usage-rules.md)
<!-- usage_rules-end -->
<!-- usage_rules:otp-start -->
## usage_rules:otp usage
[usage_rules:otp usage rules](deps/usage_rules/usage-rules/otp.md)
<!-- usage_rules:otp-end -->
<!-- ash-start -->
## ash usage
_A declarative, extensible framework for building Elixir applications._

[ash usage rules](deps/ash/usage-rules.md)
<!-- ash-end -->
<!-- ash:actions-start -->
## ash:actions usage
[ash:actions usage rules](deps/ash/usage-rules/actions.md)
<!-- ash:actions-end -->
<!-- ash:aggregates-start -->
## ash:aggregates usage
[ash:aggregates usage rules](deps/ash/usage-rules/aggregates.md)
<!-- ash:aggregates-end -->
<!-- ash:authorization-start -->
## ash:authorization usage
[ash:authorization usage rules](deps/ash/usage-rules/authorization.md)
<!-- ash:authorization-end -->
<!-- ash:calculations-start -->
## ash:calculations usage
[ash:calculations usage rules](deps/ash/usage-rules/calculations.md)
<!-- ash:calculations-end -->
<!-- ash:code_interfaces-start -->
## ash:code_interfaces usage
[ash:code_interfaces usage rules](deps/ash/usage-rules/code_interfaces.md)
<!-- ash:code_interfaces-end -->
<!-- ash:code_structure-start -->
## ash:code_structure usage
[ash:code_structure usage rules](deps/ash/usage-rules/code_structure.md)
<!-- ash:code_structure-end -->
<!-- ash:data_layers-start -->
## ash:data_layers usage
[ash:data_layers usage rules](deps/ash/usage-rules/data_layers.md)
<!-- ash:data_layers-end -->
<!-- ash:exist_expressions-start -->
## ash:exist_expressions usage
[ash:exist_expressions usage rules](deps/ash/usage-rules/exist_expressions.md)
<!-- ash:exist_expressions-end -->
<!-- ash:generating_code-start -->
## ash:generating_code usage
[ash:generating_code usage rules](deps/ash/usage-rules/generating_code.md)
<!-- ash:generating_code-end -->
<!-- ash:migrations-start -->
## ash:migrations usage
[ash:migrations usage rules](deps/ash/usage-rules/migrations.md)
<!-- ash:migrations-end -->
<!-- ash:query_filter-start -->
## ash:query_filter usage
[ash:query_filter usage rules](deps/ash/usage-rules/query_filter.md)
<!-- ash:query_filter-end -->
<!-- ash:querying_data-start -->
## ash:querying_data usage
[ash:querying_data usage rules](deps/ash/usage-rules/querying_data.md)
<!-- ash:querying_data-end -->
<!-- ash:relationships-start -->
## ash:relationships usage
[ash:relationships usage rules](deps/ash/usage-rules/relationships.md)
<!-- ash:relationships-end -->
<!-- ash:signals-start -->
## ash:signals usage
[ash:signals usage rules](deps/ash/usage-rules/signals.md)
<!-- ash:signals-end -->
<!-- ash:temporal-start -->
## ash:temporal usage
[ash:temporal usage rules](deps/ash/usage-rules/temporal.md)
<!-- ash:temporal-end -->
<!-- ash:testing-start -->
## ash:testing usage
[ash:testing usage rules](deps/ash/usage-rules/testing.md)
<!-- ash:testing-end -->
<!-- ash_events-start -->
## ash_events usage
_The extension for tracking changes to your resources via a centralized event log, with replay functionality._

[ash_events usage rules](deps/ash_events/usage-rules.md)
<!-- ash_events-end -->
<!-- ash_json_api-start -->
## ash_json_api usage
_The JSON:API extension for the Ash Framework._

[ash_json_api usage rules](deps/ash_json_api/usage-rules.md)
<!-- ash_json_api-end -->
<!-- ash_oban-start -->
## ash_oban usage
_The extension for integrating Ash resources with Oban._

[ash_oban usage rules](deps/ash_oban/usage-rules.md)
<!-- ash_oban-end -->
<!-- ash_oban:best_practices-start -->
## ash_oban:best_practices usage
[ash_oban:best_practices usage rules](deps/ash_oban/usage-rules/best_practices.md)
<!-- ash_oban:best_practices-end -->
<!-- ash_oban:debugging_and_error_handling-start -->
## ash_oban:debugging_and_error_handling usage
[ash_oban:debugging_and_error_handling usage rules](deps/ash_oban/usage-rules/debugging_and_error_handling.md)
<!-- ash_oban:debugging_and_error_handling-end -->
<!-- ash_oban:defining_triggers-start -->
## ash_oban:defining_triggers usage
[ash_oban:defining_triggers usage rules](deps/ash_oban/usage-rules/defining_triggers.md)
<!-- ash_oban:defining_triggers-end -->
<!-- ash_oban:multi_tenancy_support-start -->
## ash_oban:multi_tenancy_support usage
[ash_oban:multi_tenancy_support usage rules](deps/ash_oban/usage-rules/multi_tenancy_support.md)
<!-- ash_oban:multi_tenancy_support-end -->
<!-- ash_oban:scheduled_actions-start -->
## ash_oban:scheduled_actions usage
[ash_oban:scheduled_actions usage rules](deps/ash_oban/usage-rules/scheduled_actions.md)
<!-- ash_oban:scheduled_actions-end -->
<!-- ash_oban:setting_up_ash_oban-start -->
## ash_oban:setting_up_ash_oban usage
[ash_oban:setting_up_ash_oban usage rules](deps/ash_oban/usage-rules/setting_up_ash_oban.md)
<!-- ash_oban:setting_up_ash_oban-end -->
<!-- ash_oban:triggering_jobs_programmatically-start -->
## ash_oban:triggering_jobs_programmatically usage
[ash_oban:triggering_jobs_programmatically usage rules](deps/ash_oban/usage-rules/triggering_jobs_programmatically.md)
<!-- ash_oban:triggering_jobs_programmatically-end -->
<!-- ash_oban:working_with_actors-start -->
## ash_oban:working_with_actors usage
[ash_oban:working_with_actors usage rules](deps/ash_oban/usage-rules/working_with_actors.md)
<!-- ash_oban:working_with_actors-end -->
<!-- ash_phoenix-start -->
## ash_phoenix usage
_Utilities for integrating Ash and Phoenix_

[ash_phoenix usage rules](deps/ash_phoenix/usage-rules.md)
<!-- ash_phoenix-end -->
<!-- ash_phoenix:best_practices-start -->
## ash_phoenix:best_practices usage
[ash_phoenix:best_practices usage rules](deps/ash_phoenix/usage-rules/best_practices.md)
<!-- ash_phoenix:best_practices-end -->
<!-- ash_phoenix:debugging_form_submissions-start -->
## ash_phoenix:debugging_form_submissions usage
[ash_phoenix:debugging_form_submissions usage rules](deps/ash_phoenix/usage-rules/debugging_form_submissions.md)
<!-- ash_phoenix:debugging_form_submissions-end -->
<!-- ash_phoenix:error_handling-start -->
## ash_phoenix:error_handling usage
[ash_phoenix:error_handling usage rules](deps/ash_phoenix/usage-rules/error_handling.md)
<!-- ash_phoenix:error_handling-end -->
<!-- ash_phoenix:form_integration-start -->
## ash_phoenix:form_integration usage
[ash_phoenix:form_integration usage rules](deps/ash_phoenix/usage-rules/form_integration.md)
<!-- ash_phoenix:form_integration-end -->
<!-- ash_phoenix:nested_forms-start -->
## ash_phoenix:nested_forms usage
[ash_phoenix:nested_forms usage rules](deps/ash_phoenix/usage-rules/nested_forms.md)
<!-- ash_phoenix:nested_forms-end -->
<!-- ash_phoenix:union_forms-start -->
## ash_phoenix:union_forms usage
[ash_phoenix:union_forms usage rules](deps/ash_phoenix/usage-rules/union_forms.md)
<!-- ash_phoenix:union_forms-end -->
<!-- ash_postgres-start -->
## ash_postgres usage
_The PostgreSQL data layer for Ash Framework_

[ash_postgres usage rules](deps/ash_postgres/usage-rules.md)
<!-- ash_postgres-end -->
<!-- ash_postgres:advanced_features-start -->
## ash_postgres:advanced_features usage
[ash_postgres:advanced_features usage rules](deps/ash_postgres/usage-rules/advanced_features.md)
<!-- ash_postgres:advanced_features-end -->
<!-- ash_postgres:best_practices-start -->
## ash_postgres:best_practices usage
[ash_postgres:best_practices usage rules](deps/ash_postgres/usage-rules/best_practices.md)
<!-- ash_postgres:best_practices-end -->
<!-- ash_postgres:check_constraints-start -->
## ash_postgres:check_constraints usage
[ash_postgres:check_constraints usage rules](deps/ash_postgres/usage-rules/check_constraints.md)
<!-- ash_postgres:check_constraints-end -->
<!-- ash_postgres:configuration-start -->
## ash_postgres:configuration usage
[ash_postgres:configuration usage rules](deps/ash_postgres/usage-rules/configuration.md)
<!-- ash_postgres:configuration-end -->
<!-- ash_postgres:custom_indexes-start -->
## ash_postgres:custom_indexes usage
[ash_postgres:custom_indexes usage rules](deps/ash_postgres/usage-rules/custom_indexes.md)
<!-- ash_postgres:custom_indexes-end -->
<!-- ash_postgres:custom_sql_statements-start -->
## ash_postgres:custom_sql_statements usage
[ash_postgres:custom_sql_statements usage rules](deps/ash_postgres/usage-rules/custom_sql_statements.md)
<!-- ash_postgres:custom_sql_statements-end -->
<!-- ash_postgres:foreign_keys-start -->
## ash_postgres:foreign_keys usage
[ash_postgres:foreign_keys usage rules](deps/ash_postgres/usage-rules/foreign_keys.md)
<!-- ash_postgres:foreign_keys-end -->
<!-- ash_postgres:migrations-start -->
## ash_postgres:migrations usage
[ash_postgres:migrations usage rules](deps/ash_postgres/usage-rules/migrations.md)
<!-- ash_postgres:migrations-end -->
<!-- ash_postgres:multitenancy-start -->
## ash_postgres:multitenancy usage
[ash_postgres:multitenancy usage rules](deps/ash_postgres/usage-rules/multitenancy.md)
<!-- ash_postgres:multitenancy-end -->
<!-- guarded_struct-start -->
## guarded_struct usage
_Build Elixir structs with validation, sanitization, nested sub-structs, conditional fields, pattern-keyed maps, and an Ash extension. Built on Spark._

[guarded_struct usage rules](deps/guarded_struct/usage-rules.md)
<!-- guarded_struct-end -->
<!-- guarded_struct:api-start -->
## guarded_struct:api usage
[guarded_struct:api usage rules](deps/guarded_struct/usage-rules/api.md)
<!-- guarded_struct:api-end -->
<!-- guarded_struct:ash-start -->
## guarded_struct:ash usage
[guarded_struct:ash usage rules](deps/guarded_struct/usage-rules/ash.md)
<!-- guarded_struct:ash-end -->
<!-- guarded_struct:conditional-start -->
## guarded_struct:conditional usage
[guarded_struct:conditional usage rules](deps/guarded_struct/usage-rules/conditional.md)
<!-- guarded_struct:conditional-end -->
<!-- guarded_struct:core-keys-start -->
## guarded_struct:core-keys usage
[guarded_struct:core-keys usage rules](deps/guarded_struct/usage-rules/core-keys.md)
<!-- guarded_struct:core-keys-end -->
<!-- guarded_struct:derive-start -->
## guarded_struct:derive usage
[guarded_struct:derive usage rules](deps/guarded_struct/usage-rules/derive.md)
<!-- guarded_struct:derive-end -->
<!-- guarded_struct:dsl-start -->
## guarded_struct:dsl usage
[guarded_struct:dsl usage rules](deps/guarded_struct/usage-rules/dsl.md)
<!-- guarded_struct:dsl-end -->
<!-- guarded_struct:errors-start -->
## guarded_struct:errors usage
[guarded_struct:errors usage rules](deps/guarded_struct/usage-rules/errors.md)
<!-- guarded_struct:errors-end -->
<!-- guarded_struct:extensions-start -->
## guarded_struct:extensions usage
[guarded_struct:extensions usage rules](deps/guarded_struct/usage-rules/extensions.md)
<!-- guarded_struct:extensions-end -->
<!-- guarded_struct:validators-start -->
## guarded_struct:validators usage
[guarded_struct:validators usage rules](deps/guarded_struct/usage-rules/validators.md)
<!-- guarded_struct:validators-end -->
<!-- igniter-start -->
## igniter usage
_A code generation and project patching framework_

[igniter usage rules](deps/igniter/usage-rules.md)
<!-- igniter-end -->
<!-- mishka_gervaz-start -->
## mishka_gervaz usage
_Mishka Gervaz is a comprehensive, declarative UI library for the Ash ecosystem — define tables, forms, and data-driven interfaces entirely through DSL, with built-in sorting, filtering, real-time updates, and extensible templates._

[mishka_gervaz usage rules](deps/mishka_gervaz/usage-rules.md)
<!-- mishka_gervaz-end -->
<!-- mishka_gervaz:customization-start -->
## mishka_gervaz:customization usage
[mishka_gervaz:customization usage rules](deps/mishka_gervaz/usage-rules/customization.md)
<!-- mishka_gervaz:customization-end -->
<!-- mishka_gervaz:form-start -->
## mishka_gervaz:form usage
[mishka_gervaz:form usage rules](deps/mishka_gervaz/usage-rules/form.md)
<!-- mishka_gervaz:form-end -->
<!-- mishka_gervaz:mounting-start -->
## mishka_gervaz:mounting usage
[mishka_gervaz:mounting usage rules](deps/mishka_gervaz/usage-rules/mounting.md)
<!-- mishka_gervaz:mounting-end -->
<!-- mishka_gervaz:table-start -->
## mishka_gervaz:table usage
[mishka_gervaz:table usage rules](deps/mishka_gervaz/usage-rules/table.md)
<!-- mishka_gervaz:table-end -->
<!-- mishka_gervaz:troubleshooting-start -->
## mishka_gervaz:troubleshooting usage
[mishka_gervaz:troubleshooting usage rules](deps/mishka_gervaz/usage-rules/troubleshooting.md)
<!-- mishka_gervaz:troubleshooting-end -->
<!-- mishka_pay-start -->
## mishka_pay usage
_A payment SDK for Elixir: plugin-based providers, Stripe in full, PayPal included, with or without Ash._

[mishka_pay usage rules](deps/mishka_pay/usage-rules.md)
<!-- mishka_pay-end -->
<!-- mishka_pay:ash-start -->
## mishka_pay:ash usage
[mishka_pay:ash usage rules](deps/mishka_pay/usage-rules/ash.md)
<!-- mishka_pay:ash-end -->
<!-- mishka_pay:paypal-start -->
## mishka_pay:paypal usage
[mishka_pay:paypal usage rules](deps/mishka_pay/usage-rules/paypal.md)
<!-- mishka_pay:paypal-end -->
<!-- mishka_pay:providers-start -->
## mishka_pay:providers usage
[mishka_pay:providers usage rules](deps/mishka_pay/usage-rules/providers.md)
<!-- mishka_pay:providers-end -->
<!-- mishka_pay:stripe-start -->
## mishka_pay:stripe usage
[mishka_pay:stripe usage rules](deps/mishka_pay/usage-rules/stripe.md)
<!-- mishka_pay:stripe-end -->
<!-- mishka_pay:subscriptions-start -->
## mishka_pay:subscriptions usage
[mishka_pay:subscriptions usage rules](deps/mishka_pay/usage-rules/subscriptions.md)
<!-- mishka_pay:subscriptions-end -->
<!-- mishka_pay:testing-start -->
## mishka_pay:testing usage
[mishka_pay:testing usage rules](deps/mishka_pay/usage-rules/testing.md)
<!-- mishka_pay:testing-end -->
<!-- mishka_pay:webhooks-start -->
## mishka_pay:webhooks usage
[mishka_pay:webhooks usage rules](deps/mishka_pay/usage-rules/webhooks.md)
<!-- mishka_pay:webhooks-end -->
<!-- sobelow-start -->
## sobelow usage
_Security-focused static analysis for Elixir & the Phoenix framework_

[sobelow usage rules](deps/sobelow/usage-rules.md)
<!-- sobelow-end -->
<!-- usage_rules-start -->
## usage_rules usage
_A config-driven dev tool for Elixir projects to manage AGENTS.md files and agent skills from dependencies_

[usage_rules usage rules](deps/usage_rules/usage-rules.md)
<!-- usage_rules-end -->
<!-- usage_rules:elixir-start -->
## usage_rules:elixir usage
[usage_rules:elixir usage rules](deps/usage_rules/usage-rules/elixir.md)
<!-- usage_rules:elixir-end -->
<!-- usage_rules:otp-start -->
## usage_rules:otp usage
[usage_rules:otp usage rules](deps/usage_rules/usage-rules/otp.md)
<!-- usage_rules:otp-end -->
<!-- usage-rules-end -->
