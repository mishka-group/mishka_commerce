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
3. **The guide of the area you change**, in `docs/agents/`: `catalogue.md`, `buyers.md`, `stock.md`, `offers.md`, `carts.md`, `pay.md`, `money.md`,
   `store.md`, `tables-and-forms.md`, `test-kit.md`, `events-and-plugins.md`. `docs/INDEX.md` lists every
   page, with the decisions (`docs/adr/README.md`) and the handoffs by area.
4. **The page's issue** (#23 to #69) and #3, what every page shares. The plan is #1, its stages #4 to #18, what
   other repos add #19 to #22. A page issue wins over the design.

**When the skill and this file disagree, follow the skill** and write the two lines in `FRICTION.md`, so one of
them is put right. One thing stands over the skill: a decision here that names the owner and a date.

Read these when the task gets there:

| Before you | Read |
|---|---|
| write Elixir: a function, a process, an error, a test, a dependency | the one page of `docs/principles/README.md` that fits |
| add a file or a folder, or look for which repo has something | `docs/STRUCTURE.md` |
| start a clone, a server, a browser check, or end a task | `docs/agents/working.md` |
| write a word a person reads | `docs/agents/words.md` |
| format a number, money, a date, a list or an order; touch languages, translations or pictures | `.claude/skills/mishka-localize-image/SKILL.md` |
| add a dependency, a resource, a mix task, a macro or a DSL | `docs/agents/generators.md` |
| add a page, a route, a menu entry or a hook | `docs/agents/extension-wiring.md`, then `docs/agents/admin-pages.md` |
| design data, a rule, a reaction or a job | `docs/agents/ash.md`, `docs/agents/guarded-struct.md` |
| write a test | `docs/agents/test-kit.md`, then `docs/agents/testing.md` |
| fire or add an event, or a plugin kind | `docs/agents/events-and-plugins.md`, `usage-rules/events.md` |
| write a job that changes something | `docs/agents/jobs-that-run-twice.md` |
| change something other code or another repo leans on | `.claude/skills/blast-radius/SKILL.md` |
| meet a page that hangs, a job that stalls, a message that never comes, or memory that grows | `docs/agents/insider.md` to record it, `docs/agents/recon.md` to ask one question; `docs/agents/debugging-tools.md` for a page that breaks on a click |
| see a change working as a person would | `.claude/skills/verify/SKILL.md` |
| use a library | its usage rules, linked in `dependency-rules.md` |
| commit, open an issue or a PR, land, hand over | `docs/contracts.md` |
| review a change | `REVIEW.md` |
| read, make or label an issue | `docs/agents/issue-tracker.md`, `docs/agents/triage-labels.md` |
| look for a word or a decision | `GLOSSARY.md`, `docs/adr/README.md` (`docs/agents/domain.md` says how) |
| touch a UI kit component | the usage rules of [Mishka Chelekom](https://github.com/mishka-group/mishka_chelekom/blob/master/usage-rules.md) |
| change the shared CI or release a package | `.claude/skills/mishka-ci/`, `.claude/skills/mishka-release/` |

Mishka CMS is the platform this runs on: read the host's `AGENTS.md`, `FRICTION.md` and `docs/`
(`mishka-group/mishka_cms`) before designing anything. Where they and this file disagree, ask.

## Where a change goes

Put each fix in the repo that owns the behaviour. Work in this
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

- The gate is `mix ci`; what each step catches is in `docs/guardrails.md`, and no rule a tool holds is repeated here. It
  passes before a push.
- Once per clone: `git config core.hooksPath .githooks`.
- The owner's checkouts, port 4040 and the `mishka_cms_dev` database are the owner's test bench: agents read them only.
  Each agent works in its own clone or worktree, with its own port, database (`DB_NAME`) and `MIX_TEST_PARTITION`.
- Every link given to the owner uses `http://localhost:<port>`, never `127.0.0.1`.
- A worktree is removed only after its commits are proven to be elsewhere, so no work is lost.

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

**Migrations and resource snapshots are made and changed only by `mix ash.codegen <name>`, never by hand**: no file in
`priv/repo/migrations/` or `priv/resource_snapshots/` is written, edited or deleted, a generated one that looks wrong
included. A migration written by hand drifts from its snapshot, and the next codegen then writes a wrong one. Change the
resource and run it again; when that cannot fix it, stop and ask the owner. Here both folders are only the suite's database,
and gitignored.

1. **Think before coding**: state your assumptions; when a request can be read more than one way,
   ask instead of guessing; push back with reasons.
2. **Simplicity first**: no unrequested features, abstractions or configurability; if 200 lines could
   be 50, rewrite. Never cut validation, security or error handling to get there.
3. **Reuse before you write, mishka_cms_core first**: it is in every Mishka project and already has most helpers an
   extension needs (permissions, tenant and site checks, the admin site pick, settings, activity, notices, install, test
   factories, the admin components). Search it before writing any helper; when it lacks a generic one, add it there, not
   here. Then Ash, AshOban, mishka_installer events, mishka_gervaz, guarded_struct, mishka_pay, and
   `Phoenix.LiveView.JS` before a JS hook.
4. **Ash for everything**: data, rules and work live in Ash resources and actions (validations,
   changes, preparations, policies, calculations, aggregates, AshOban triggers). No Ecto query, no
   context module and no business logic in a LiveView when Ash can say it.
5. **Plugin-based everywhere**: a carrier, a rate, an order step, a discount kind, a report, an
   import format or a card on a page is a plugin on a Mishka Installer event, and every place another
   package may want to extend fires an event. Commerce stays small: a warehouse system, a point of
   sale, a marketplace, a tax engine or an AI of its own never goes into it (#1).
6. **mishka_gervaz for every table and every form, no exception** (owner, 2026-12-21): declared in the resource's DSL, never
   a hand-written `<table>`, `<form>`, `<.form>` or input. When its look or shape cannot draw what the design shows, the
   answer is a custom adapter, template or field type **inside this repo**, still run by gervaz
   (`docs/agents/tables-and-forms.md`), never a page of its own markup. First read how the other Mishka extensions declare the same
   kind (`docs/agents/working.md`, "Learn from the existing code") and follow that shape. What gervaz cannot do and several
   extensions need goes into gervaz, on its one branch (#19).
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
13. **guarded_struct for every shape, in its advanced form**: every struct and map-shaped value, inside an Ash resource
    (`GuardedStruct.AshResource`, `auto_wire true`) or outside it; never `defstruct`, a hand-made `new/1` or several small
    modules for one shape. **The pattern of Mishka Automation with guarded_struct is always the preferred one** (owner,
    2026-12-22): one nested shape made through `builder/1` in place of several small struct modules, so files go away. Look for
    the option that says it before writing code. Which option, and where a shape belongs: `docs/agents/guarded-struct.md`,
    before declaring data.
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
17. **Apache-2.0 and REUSE**: every new source file starts with the SPDX header `mix.exs` has; a file that cannot carry one is
    listed in `REUSE.toml`. `reuse lint` passes before a push. `CHANGELOG.md` says only `- Initial version` under 0.0.1;
    from 0.0.2 on, every change a user sees gets a line.
<!-- REUSE-IgnoreEnd -->
18. **Every word a person reads goes through gettext, the CMS's way**: the backend is the core's,
    `MishkaCmsCore.Gettext`; this repo has no backend and no `priv/gettext` of its own. No literal string in a
    template, a flash or a notice, and never `inspect/1` or an exception's text for a refusal: it is a translated
    sentence. Messages are MessageFormat 2; text that is stored or leaves a page is
    `MishkaCmsCore.Localized.plain/3`; a permission name is written whole. **An extension brings
    English alone** (ADR 0060): no text in another language in `lib` or `priv`, but for the products of the sample shops.
    The site translates it: a visitor's words on the CMS page Translations, the rest in its own catalogue, gathered by
    `mix mishka_cms_core.gettext.collect`. The way for each kind of text: `docs/agents/words.md`.
19. **The code style is the `mishka-code-design` skill, always**: its `SKILL.md` and the reference for the area, before
    writing or changing any Elixir here, even a small fix. No comment stands inside a function, a list or above a `defp`: a
    name or a `@doc` says it. An old comment is put right when its code changes anyway, not in a sweep. The skill is a copy of
    the shared one; when a newer copy lands in any public Mishka repo, bring it here in its own commit.
20. **Telemetry wherever it helps, the mishka_installer way**: every step a person or an operator may want to watch, count
    or alert on emits a `:telemetry` event, a span for work that takes time and an event for a moment, so others build their
    own tools on it. Names are `[:mishka_cms, :commerce_<area>, …]`; metadata names the subject and the cause, never a secret,
    a body or personal data; the moduledoc of the emitting module lists it under "Telemetry", and a test attaches to it. A new
    feature without its events is not finished. How: the skill, `references/telemetry.md`.
21. **The Ash ecosystem first, checked deeply in the newest docs**: before designing data, rules, reactions, history or
    jobs, read the newest docs of Ash and its extensions on hexdocs and the Ash blog (<https://ash-hq.org/blog>), where new
    features land first. Use what they offer before writing it; when it does not fit, write why in `docs/agents/ash.md`, with
    the date and the version. This repo is always multi-tenant and event-based, and its log is AshEvents (#1). A resource that
    reacts to another resource's action does it by a signal, never by an `after_action` that calls the other domain; another
    extension extends us by mishka_installer events, never by our signals. "The state at a past time" and "a change that takes
    effect later" are a temporal resource first. Both, with their limits: `docs/agents/ash.md`.
22. **Ash's newest features are re-checked at every Ash bump**: when `mix.lock` moves Ash or an
    Ash extension, read its CHANGELOG and the blog since the last version, and update
    `docs/agents/ash.md` with what we now use or why we do not yet.
23. **Read the library's source before writing a helper for it**: before any helper, wrapper, query, worker, check or plugin
    around a library, look in `deps/<pkg>` and its companions (Oban Web and Oban's plugins for Oban, the Ash extensions for Ash)
    for what already does it. When it exists, call it. When it does not, take the shape of how they solved the nearest problem,
    so ours reads like theirs. The commit or the handoff names what you checked (`deps/oban/lib/oban/...`).
24. **One copy of each helper, in the closest folder of its callers**: a function written the same way in two modules moves
    to `_helpers.ex` of the closest folder that holds every caller (`MishkaCommerce.Buyers.Helpers`), and once that holds two
    topics or passes about 150 lines, to `__helpers/<topic>.ex` in its place (`MishkaCommerce.Helpers.Secret`). A folder has one
    or the other, never both. Helpers are pure, with `@doc`, `@spec` and a test at the mirrored path. The full rules: the
    skill, `references/structure.md`.
25. **Every store is isolated by `site_id`** (#1): attribute multitenancy on a private `site_id`, given to a resource by one
    policy fragment per permission area. A master reads All stores through `:master_read` and changes one store; every form
    works for a master (with a store choice) and for a store admin. The tenant test covers a resource from its first commit. A
    store's keys are never used for another. A tenant narrows only what an action reads: a query from `data_layer_query` names
    its store in the filter (`site_id == ^site_id`), and each such report has a test with two stores.
    **What a visitor is not shown, no answer tells**: a filter, a sort, a relationship or a count gives a hidden value away
    too, and Ash does not hold one that goes through a relationship to the field policies at its end. Before a resource gets a
    `public_` or `my_` read, or is reached from one: `docs/agents/ash.md`, "What a visitor is not shown".
26. **Event names follow one rule** and are written once, in `MishkaCommerce.Events`:
    `commerce:<page>:<place>` is a place on a page a plugin fills, `commerce:<record>:before_<verb>`
    runs before Commerce does something and its answer is read, and a past tense
    (`commerce:order:placed`) tells what happened, nothing is read back. A `before_` point that cannot
    run, raises or runs out of time refuses the action: a failing plugin is never the same as no
    plugin. A plugin that is off leaves no part on any page.
27. **Payments and money** (#1): payments go only through `mishka_pay`, with keys per store in a test
    and a live set. Tax is the provider's tax service. An amount is ex_money's `Money`,
    of the type `MishkaCommerce.Amount`, never a float: `docs/agents/money.md`.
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
    kit components on an installer-made CMS page, never a public LiveView nor a controller that
    draws HTML ([ADR 0066](docs/adr/0066-every-page-a-visitor-sees-is-a-page-of-the-site.md)).

## The loop

1. Before acting, read the state as text: the server log, page text, the browser console. Not
   screenshots first.
2. After acting, prove it independently: a test written from the requirement that goes red with the
   fix taken out and green with it back, or a review by someone who is not the author (`/code-review`).
   When a result surprises you, re-check your own steps first; suspect the tool or the browser last.
   Say how far you proved it: unit test, a browser, another repo, or the released package. Name what you
   could not reach and why, never pass over it in silence.
3. Every guess or missing tool is a row in `FRICTION.md`.
4. A stage ends with no `open` row in `FRICTION.md`: each one closed as a check, a rule, a helper or
   a decision.

## Testing

- While you work, run the tests of what you changed; run the full gate once, at the end. Run a test that passed, or a benchmark,
  again only when something under it changed or you are asked: it costs minutes and tells nothing new.
- For a migration, money, a permission, or a bug that is hard to repeat, check as much as it needs: there a miss costs more
  than the time.
- Do what was asked. Other useful work you saw is listed at the end and left alone.
- Check what another agent reports, in the code or by a run, before you act on it.
- A feature comes with the test structure that helps build it: its verbs in the test kit (`lib/mishka_commerce/test/`), a
  contract case per plugin kind, stand-ins for outside services, and `Igniter.Test` for every mix task.
- No sleeps, retries or longer timeouts: wait on messages and telemetry. `async: true` unless the test changes something
  every test sees. A slow test (`--slowest 10`) is found, its cause named and refactored before the commit.
- A fresh clone has no migrations: `MIX_ENV=test mix ash.codegen setup` first.
- Every control has a `data-testid`.
- **"e2e" means the owner's Chrome, not Playwright**: `docs/agents/working.md`, "A browser check".
- **The truth test**: a payment stage is called done only after its flow ran once against the provider's sandbox (#1).
- When a page hangs, a job stalls or a test waits on a message that never comes, watch the running node before guessing:
  `docs/agents/insider.md`.

## Commits and the end of a task

- The plan is the issues of this repo: read the open ones before starting, and name them in commits and PRs (`Fixes #N`,
  `Part of #N`).
- Here a task is commits on `master`, pushed once `mix ci` passes (owner, 2026-12-21); in any other repo it is commits on the
  repo's one open PR. Staged by path; never amend, force-push or rebase what is pushed: others build on it.
- Research goes on the issue as a comment.
- When a hook refuses a command, hand it to the owner; never try another spelling.
- Only the owner merges, releases or deploys.
- **A shared file for agents that changes or is added here goes to [my-ai-project-setup](https://github.com/shahryarjb/my-ai-project-setup) too, as a PR**: a skill,
  a hook, a check, a principle, a guide or a rule that holds in every project. The steps: `docs/contracts.md`, "A shared file changed".
- A gap is a limit, a missing piece or a TODO written anywhere. The commit that writes one adds its `TODO.md` line with the
  issue's link; the commit that fixes it removes the line and updates every place that names it
  (`docs/agents/working.md`, "Known gaps").
- A task is done when the list of `docs/contracts.md`, "Landing", is done, CI is green on the last pushed commit, nothing is
  unpushed and every clone is clean. Its handoff is `docs/handoffs/YYYY-MM-DD-<task-slug>.md`; there is no handoff file at the
  root.
