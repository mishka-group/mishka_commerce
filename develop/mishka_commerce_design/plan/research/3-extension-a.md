Research 3 of 5: the house style of a plan and how an extension is built.

Issue numbers of other repos are written "no. N" so they do not link to issues here.

# Research: how a Mishka extension and its plan are made (2026-12-02)

`E/` below is the folder that holds the Mishka repos.

## 0. Things that differ from the brief (read first)

- **`mishka_file_seller_rebuild` no longer exists.** There is no such folder, and `git worktree list` shows only `E/mishka_file_seller` on `master` (head `21639cb2`, PR no. 51 merged). The rebuilt extension is `E/mishka_file_seller` master: 572 `.ex` files, 72 resource and form-resource files, 43 plugins. Section 2 is read from it.
- **`mishka_cms_core` has no `AGENTS.md`, `CLAUDE.md` or `usage-rules.md`.** It carries only `.claude/skills/mishka-code-design/`. The host `E/mishka_cms/AGENTS.md` (23 KB) holds the platform rules, so section 7 uses that in its place.
- **The local `mishka_automation` checkout is behind GitHub.** PR no. 89 ("Stage 0: the workflow engine, its pages and the visual editor") was merged on 2026-12-02 17:55 UTC, but local `master` still has 6 `.ex` files. I read the engine with `git show origin/master:<path>`, without changing the checkout. Automation is therefore not plan-only: engine, step types, triggers and templates exist. Only the AI parts are still plan-only (section 6).
- **Automation's plan text and code disagree on two names.** Plan no. 2 says steps register on `automation:steps` and pins Jido 2.4. The code uses `automation:step_types` and Jido 3 (owner decision in a 2026-11-30 comment on no. 2). Use the code's names.
- **`mishka-group/mishka_commerce`** is private and empty: 0 issues, only the 9 GitHub default labels, no milestones. The local folder holds only `develop/` (the design kit).

---

## 1. House style of a plan in issues

### 1.1 What all three repos share

- One **plan issue**, then **real GitHub sub-issues** (verified with GraphQL `subIssues` / `parent`). Every sub-issue body also starts with `Part of #N`.
- No repo uses task lists for the hierarchy. A checkbox list of issue numbers appears only as a fix order (file_seller no. 70).
- Every sub-issue ends with **Done when**: things a test, a log line or a picture can prove.
- Sentences are short and plain. Tables carry the maps (page / issue / stage, need / where).
- The plan has a table of what the CMS core must add first, and repeats that the core stays a container.
- The plan ends with a numbered "Open with the owner" list and has a "Rules that hold for every stage" list.
- Research stays in the repo: file_seller no. 3 keeps 5 research files as comments; automation has no. 26 "Research record" and 4 comments on plan no. 2.
- Local paths are stripped before posting, and an issue never links to the design canvas.

Sub-issue trees found:

| Repo | Plan | Children of the plan | Next level |
|---|---|---|---|
| mishka_file_seller | no. 14 (File seller), no. 4 (payment SDK) | no. 14 → stages no. 15-no. 24 + design no. 25; no. 4 → no. 5-no. 13 | stage → its pages (no. 17 → no. 26, no. 31, no. 32, no. 36, no. 37, no. 41, no. 42, no. 45) |
| mishka_automation | no. 2 | stages no. 3, no. 8, no. 18-no. 25, plus no. 26, no. 42, no. 44, no. 45, no. 55, no. 80 | no. 3 → no. 4-no. 7; no. 8 → steps no. 9-no. 17, pages no. 27-no. 32, shared no. 75-no. 78; page → child page (no. 27 → no. 79, no. 28 → no. 56); no. 22 → no. 46 → no. 47-no. 53 |
| mishka_cms_migration | no. 1 | no. 2-no. 15, no. 18 | none |

### 1.2 mishka-group/mishka_file_seller (the closest model for a shop)

**Labels** were made for the plan: `plan` ("A plan issue with stages and the order of work"), `stage`, `page` ("One admin or front page, with its design pictures"), `design`, `research`, plus an area label (`file seller` or `payment SDK (future own repo)`). There are no milestones.

**Title patterns**

| Kind | Pattern | Example |
|---|---|---|
| Plan | `Plan: the <product>, <one clause>` | `Plan: the File seller, a Mishka CMS extension that sells digital files` |
| Stage | `Stage F<n>: <what it delivers> (<parts>)` | `Stage F2: selling one time (checkout, orders, downloads, customer library)` |
| Page | `Page: <Name>: <what a person sees or does>` | `Page: Orders: every payment with its state` |
| Shared design | one issue | `Design: navigation, menu, how pages connect, live updates, shared patterns` (no. 25) |
| Research | `Research: <subjects>` | no. 3 |
| Later fix | `P1: <the problem as a sentence>` or `<Area>: <sentence>` | no. 54, no. 73 |

**Plan issue no. 14** (110 lines, 8.4 KB), sections in order:
1. A quote block: what is replaced, what it is built on, where research and designs are.
2. `## What it is`: one paragraph.
3. `## What it covers`: table Area / In the plan, with a last row "Later".
4. `## Pages and their issues`: table Page / Issue / Stage / Reached from, then one line naming the shared design issue.
5. `## Stages and order of work`: table Order / Stage / Issue / Needs from the SDK / Pages. It closes with "Work goes one small testable step at a time" and "A page that belongs to a stage shows only the parts that stage has built".
6. `## What Mishka CMS must add first`: table Need / Today / Where.
7. `## Rules that hold for every stage`: 7 bullets.
   - Payments only through the SDK.
   - Every resource has `site_id`.
   - Money is an integer in minor units with a currency.
   - An installer event where a site may want other logic.
   - Tests against the real provider test mode.
   - gervaz tables with streams and async reads.
   - LiveView.JS before a JS hook.
8. `## Open with the owner`: numbered.

**Stage issue** (21-25 lines, 1.2-2 KB):
- First line: `Part of no. 14. Needs no. 16, no. 7, no. 8. Pages: no. 26, no. 31, …`
- `## Goal`: one or two lines.
- `## Steps`: checkboxes, each one buildable piece; the last ones name the installer events it adds.
- `## Done when`: checkboxes; a "truth test" against the real provider is usual.
- Stages carry no pictures.

**Page issue** (110-140 lines, 9-10 KB), sections in order:
- First line: `Part of no. 17, in the plan no. 14. What every page shares (menu, live updates, forms, states): no. 25.`
- `## What it is for`
- `## Where it sits`: menu entry, route proposal, breadcrumb, what opens from it.
- `## What it holds`: numbered blocks.
- `## Tabs and filters`
- `## Forms`: one table per form (Field / Kind / Required / Rule or help), then what Save does and the toast text.
- `## Actions`: with permission names.
- `## States`: loading, empty, nothing found, pills, error.
- `## Live`: the topic and what moves.
- `## Rules`
- `## Data`: Reads / Writes / Aggregates.
- `## How to build it`: gervaz table, streams, async, one read, Oban job, the tests list.
- `## Depends on`
- `## Decisions taken in the design`
- `## Done when`: checkboxes.
- The pictures block.

**Shared design issue no. 25** (91 lines) holds:
- the six rules of the design;
- the menu table (Entry / Under it / Count shown);
- the "How pages connect" table (From / Press / Opens);
- the top bar (search, site switch, bell);
- the live updates table (Topic / Sent when / Pages that listen);
- the shared patterns (form window, drawer, confirm, Escape, toast, states, status pills);
- Done when, and the picture of the map.

**Pictures** sit at the end of the issue, between markers so a script can replace them:

```html
<!-- design-pictures:start -->
## Pictures of the design

### The page

<img width="1440" alt="07-orders-page" src="https://github.com/user-attachments/assets/<uuid>" />

### Orders: all sites.png, Orders: form by hand.png, Orders: nothing found.png

<img width="1440" alt="07-orders-more-1" src="https://github.com/user-attachments/assets/<uuid>" />
<!-- design-pictures:end -->
```

Reading them back needs a token (`E/mishka_file_seller/AGENTS.md`): `curl -sL -H "Authorization: token $(gh auth token)" -o pic.png <url>`.

**One sub-issue in full, as the model** (file_seller no. 15, labels `file seller`, `stage`):

```markdown
Part of no. 14. Page: no. 40.

## Goal
An empty but real extension inside a Mishka CMS site, and every gap of the CMS filed where it belongs.

## Steps
- [ ] Replace the old code of this repo with a new extension skeleton shaped like mishka_blog: application with its plugins, routes module, `sidebar:menus` plugin with one nested entry "File seller", `settings:register`, `installer:extension:install`.
- [ ] Permissions `admin:dashboard:file_seller:<area>` for order, refund, product, payout, provider, erase, as on the Permissions tab of no. 40.
- [ ] Store settings page with its General tab. Other tabs arrive with their stages.
- [ ] File the core needs from the table in no. 14: storage behaviour with private adapters and signed links, raw body on the webhook route, queues. Link them here.
- [ ] Decide with the owner: storage default, where invoices are made, email only first.
- [ ] CI: compile, format, touched tests locally. Full suites on GitHub CI.

## Done when
- [ ] The host compiles with the extension, the menu entry shows and opens an empty Overview.
- [ ] Each core need has its own issue, linked here, with an owner decision where one is needed.
```

### 1.3 mishka-group/mishka_automation (the largest, with the newest written contract)

**Labels**: there are no plan/stage/page labels. Each issue has its kind (`enhancement`, `documentation`, `question`, `bug`) plus one triage label: `ready-for-agent`, `ready-for-human`, `needs-info` or `needs-triage`. **Milestones** `0.0.1` to `0.0.10` exist; page issue no. 27 carries `0.0.2`.

**Title patterns**
- Plan: `Mishka Automation: workflows, AI agents and an MCP hub as a Mishka CMS extension`.
- Stage: `Stage 1: the durable engine, without AI`.
- Step issues have no prefix: `Runs and the journal: durable execution on AshOban`.
- Pages: `Admin page: Runs, every run of every workflow` and `Admin page: One run, the pipeline and the record of each step`.
- Shared: `Navigation: …` (no. 75), `Live updates: …` (no. 76), `Shared patterns: …` (no. 77), `On a phone: …` (no. 78).
- Cross-cutting rules are their own issues (no. 44 per site, no. 45 what a plugin developer writes).
- `Spike: …` with label `question`; `Proposal: …` (no. 42) for ideas that wait for a yes.

**Plan issue no. 2** (283 lines, 28 KB), sections in order:
- One picture of the whole plan: `![…](https://github.com/user-attachments/assets/…)`.
- `## Problem`
- `## Proposal`, with a ```mermaid flowchart.
- `## How it works`: bullets with a bold lead term.
- `## Decisions`: table Topic / Decision.
- `## Packages`
- `## Extension points`: table Event / A plugin adds.
- `## Design`: a thumbnail table, then `### Every page and its issue` (Page / Issue / In the menu / Opens from / Stage).
- `## Order of work`, with three sub-tables:
  - `### Order of the admin pages, by what each needs first`: Order / Priority P0-P3 / Build / Needs first / Why here.
  - `### A page before a later stage is done`: Page / Part / Shows from.
  - `### What the CMS core must add for the design`: Need / Where / Until it exists.
- `## Not planned for now`
- `## After the ten stages`
- `## Open decisions for the owner`
- `## Research record`
- `## Rules for every stage`

**Stage issue** (27-44 lines before pictures):
- `Part of no. 2.`
- A short paragraph on why this stage comes here.
- `**Done when:** …` as one bold line holding a whole scenario.
- The design thumbnails.
- Dated add-on sections: `## After the design review (2026-11-12)`, `**Pages of this stage:** …`
- A last line: `Blocked by no. 3 (set on GitHub as dependencies too, 2026-11-30).`

**Step issue** (no. 9, no. 14, no. 15; 43-65 lines):
- `Part of no. 8.`
- Bullets of what is built, with real module and event names.
- `**Done when:** …`
- Dated sections: `## From the dashboard design (date)`, `## Needed by the pages (date)` (each bullet ends with the page issues it serves), `## After the design review` with `**Pages that use this:** …`
- `Blocked by no. 9, no. 14 (…)`.
- Changes are appended as dated sections; old text is not rewritten.

**Page issue** (190-480 lines, 16-53 KB), in order:
- First line: `Part of no. 8 (Stage 1: …). Design review: no. 55. Shared rules: navigation no. 75, live updates no. 76, shared patterns no. 77, on a phone no. 78.`
- The pictures block comes first.
- `## What it is for`
- `## Where it sits`: menu, lit entry, route and query parameters, title line and buttons, opens from.
- `## What the page holds`
- `## Tabs and filters`
- `## Forms`: one `### <form name>` each.
- `## Actions`, `## States`, `## Live`, `## Rules and limits`, `## Data it needs`
- `## How to build it`
- `## Depends on`
- `## Decisions taken in the design review`
- `## Done when`: plain bullets.
- `Blocked by …`

The "How to build it" bullets are house rules worth copying word for word:
- "The list is one gervaz table… the five tile counts come from one grouped read, not one query per tile and not one per row."
- "Table rows arrive through streams, page by page… Every block (tiles, table, footer count) reads async, with one read per block. Count the queries the page makes and keep them few."
- "Client behaviour is `Phoenix.LiveView.JS` first."
- "Text an admin sees is a short human sentence. Full errors go to the log."

**Pictures** use the same markers, near the top of the issue.
- Page issues: `<img alt="…" src="…" width="100%">` for the page, then `**States**` and `**Forms and windows**` as `<table><tr><td valign="top" width="100%"><img …><br><b>caption</b></td></tr></table>`.
- Plan and stage issues: a 3-column table of thumbnails, `<td valign="top"><img alt="…" src="…" width="270"><br><b>Runs</b><br>Page issue: no. 29</td>`.
- Your memory notes say GitHub stops uploads after about 100 pictures for over an hour.

**The written contract** is `E/mishka_automation/docs/contracts.md`; file_seller's AGENTS.md says the same in fewer words.
- Issue title: `<Area>: <what a person can do when it is done>`.
- Body: `Part of #N`, the goal in one or two lines, steps as checkboxes, `Done when` checkboxes (each a test, a log line or a picture).
- Labels: only labels the repository already has. "A missing label is asked for, not created."
- Milestone: the version it ships in, from existing milestones; a new one only when the owner names the version.
- Blocking: `Blocked by #N` in the body and a GitHub dependency (`gh api repos/<o>/<r>/issues/<blocked>/dependencies/blocked_by -F issue_id=<id>`).
- A step is a GitHub sub-issue (`gh api repos/<o>/<r>/issues/<parent>/sub_issues -F sub_issue_id=<child id>`).
- A changed decision is a dated comment or dated section, never a rewrite of old text.
- `gh pr edit` fails on that repo (Projects classic); PR labels and milestone are set through REST.

### 1.4 mishka-group/mishka_cms_migration (the shape the owner first accepted; the shortest)

There are no labels, milestones or pictures. Titles are plain noun phrases (`Posts, categories and tags, with content conversion`).

**Plan no. 1** (42 lines, 3.4 KB):
- `## Problem`
- `## Proposal`: two paragraphs, a ```mermaid flowchart, then bullets with bold leads (**Where it shows**, **UI**, **Run model**, **Admin choices per run**, **Events it fires**, **Host**).
- `## Order of work`: "The sub-issues below are the plan, in that order".
- `## Not planned`

**Sub-issue** (9-14 lines, 300-1100 bytes): `Part of no. 1.`, 3 to 6 bullets with real resource and event names, and one bold `**Done when:**` line. In full (no. 2):

```markdown
Part of no. 1.

- A plugin-only extension wired through Mishka Installer, registered like `mishka_blog` (`MishkaBlog.Application.plugins/0`).
- One source behaviour every source plugin implements (list items, fetch an item, normalize it).
- `MigrationRun` / `MigrationItem` resources: site, source host, source kind + id → CMS resource + id, source modified time, content hash, outcome.
- Oban queue `migration` (limit 1, unique per site), progress over PubSub.
- Events: `migration:content:convert`, `migration:item:before_import`, `migration:import:finished`.
- Host: `mishka_dep`, Ash domain, Oban queue.

**Done when:** a fake source plugin runs a dry run and an import end to end, and a second run updates instead of duplicating.
```

A dependency on another repo is written in the bullet: "needs mishka-group/mishka_blog#6 first".

### 1.5 What to decide before filing in mishka_commerce

- **Labels.** file_seller made `plan/stage/page/design/research`. Automation uses triage labels and milestones, and its contract forbids inventing labels. mishka_commerce has neither set, so this is an owner question, or a choice to state.
- **Milestones.** None exist in mishka_commerce.

---

## 2. How an extension is built (from `E/mishka_file_seller`, master)

A shorter recipe of the same wiring, written for agents, is `docs/agents/extension-wiring.md` in mishka_automation (`origin/master`). It names the files to copy from Blog, Document and File seller.

### 2.1 Folder layout

```
lib/mishka_file_seller.ex                 the Ash domain (MishkaGervaz.Domain) + a few defdelegates
lib/mishka_file_seller/application.ex     plugins/0 (grouped by event, one comment each) + start/2
lib/mishka_file_seller/repo.ex, provision.ex, permissions.ex, events.ex, plugin_run.ex
lib/mishka_file_seller/plugins/           43 mishka_installer plugins (installer, seed, *_settings, topbar_*, …)
lib/mishka_file_seller/resources/         flat: one file per resource, `<name>_form.ex` for a form resource
lib/mishka_file_seller/resources/__changes|__validations|__calculations|__policies|__mixins|__types|__filters|__preparations/
lib/mishka_file_seller/<concern>.ex       flat logic modules (checkout.ex, coupons.ex, tax.ex, storage.ex, …)
lib/mishka_file_seller/dashboard/         CMS dashboard widgets
lib/mishka_file_seller/activity.ex        the Activity source
lib/mishka_file_seller/storefront/        what kit components read (storefront/account/* as the buyer)
lib/mishka_file_seller_web/routes.ex, sidebar_menu.ex, topbar_*.ex
lib/mishka_file_seller_web/live/admin/dashboard/<page>/index.ex (+ index.html.heex)
lib/mishka_file_seller_web/templates/     custom gervaz table templates (coupon_rows.ex, product_card.ex, …)
lib/mishka_file_seller_web/form_adapter.ex, table_template.ex, design.ex
lib/mishka_file_seller_web/buyer/         the kit components' modules (Library, Orders, …)
lib/mishka_file_seller_web/controllers/   only what cannot be a page (buy, webhook, download, license API)
priv/cms_ui_kits/mishka_file_seller.json  the storefront UI kit bundle
AGENTS.md, FRICTION.md, .claude/skills/mishka-code-design/
```

Resource modules are flat (`MishkaFileSeller.Coupon`). Helpers follow core's double-underscore folders: `resources/__changes/x.ex` is `MishkaFileSeller.Resources.Changes.X`.

### 2.2 Domain

`E/mishka_file_seller/lib/mishka_file_seller.ex`:

```elixir
use Ash.Domain, otp_app: :mishka_file_seller, validate_config_inclusion?: false,
  extensions: [MishkaGervaz.Domain]
use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

mishka_gervaz do
  table do
    actor_key :current_user
    ui_adapter MishkaGervaz.UIAdapters.Tailwind
    pagination do type :load_more; page_size 20 end
    realtime do pubsub MishkaCmsCore.PubSub end
  end
  form do submit do create label: fn -> dgettext("mishka_gervaz", "Create") end … end end
end

resources do
  resource MishkaFileSeller.Product do
    define :list_products, action: :read
    define :publish_product, action: :publish
  end
end
```

Table and form defaults are declared once on the domain. Form resources (not stored) are listed in the domain too.

### 2.3 Multitenancy: a row belongs to one site

One Spark fragment per permission area gives a resource both its policies and its site, so neither can be forgotten (`E/mishka_file_seller/lib/mishka_file_seller/resources/policies.ex`):

```elixir
use Ash.Resource, fragments: [MishkaFileSeller.Resources.Policies.Coupon, …]

# what the fragment adds (macro __using__(area)):
multitenancy do
  strategy :attribute
  attribute :site_id
  global? false
end
relationships do
  belongs_to :site, MishkaCmsCore.Runtime.Site do
    read_action :read_any; allow_nil? false; public? true; attribute_public? false
  end
end
actions do
  read :master_read do multitenancy :bypass_all; pagination keyset?: true, … end
end
policies do
  policy always() do
    access_type :strict
    authorize_if {MishkaCmsCore.Accounts.Checks.AccessPermissions, permissions: [<area name>]}
  end
  policy action(:master_read) do authorize_if actor_attribute_equals(:site_id, nil) end
  policy action_type([:read, :update, :destroy]) do
    authorize_if actor_attribute_equals(:site_id, nil)
    authorize_if expr(^ref(:site_id) == ^actor(:site_id))
  end
end
```

- `site_id` is private: no action accepts it, and Ash writes it from `tenant:`.
- A master on "All sites" reads with no tenant through `:master_read` only. gervaz picks it by itself (`read {:master_read, :read}`).
- A master saving in All sites names the site in the form (`field :site_id, :relation`, action `:master_save`); `MishkaFileSeller.Resources.Changes.ChosenSite` makes it the tenant.
- Three checks enforce it: `test/mishka_file_seller/tenant_test.exs`, `mix mishka_file_seller.authorizers` (every action has a policy), and `schema_test.exs` (every foreign key indexed).
- AshOban triggers list tenants with `list_tenants &MishkaFileSeller.Sites.ids/0`.

### 2.4 Registering with mishka_installer

A plugin is a module with `use MishkaInstaller.Event.Hook, event: "...", initial: %{priority: n}` and `call/1`. It works only once it is in `MishkaFileSeller.Application.plugins/0`; all of them are children of the app supervisor. Core events the store answers (from `application.ex`):

| Event | Plugin | For |
|---|---|---|
| `installer:extension:install` | `Plugins.Installer` | set the store up on one site when an admin asks |
| `installer:seed` | `Plugins.Seed` | parts of the installer checklist |
| `settings:register` | `Plugins.StoreSettings`, `TaxSettings`, `CheckoutSettings`, … | per-site settings tab |
| `sidebar:menus` | `MishkaFileSellerWeb.SidebarMenu`, `TopbarItems`, `TopbarSites`, `TopbarBands` | menu, page gates, top bar |
| `topbar:needs`, `topbar:search` | `Plugins.TopbarNeeds`, `Plugins.TopbarSearch` | bell, search |
| `sidebar:status`, `doctor:checks` | `Plugins.SidebarStatus`, `Plugins.DoctorChecks` | what is wrong, check and repair |
| `dashboard:widgets` | `Dashboard.RevenueToday`, `Dashboard.Store` | CMS dashboard cards |
| `activity:sources` | `MishkaFileSeller.Activity` | Activity page |
| `agent:operations` | `Plugins.AgentOperations` | writes an agent receipt can be kept for |
| `seo:sitemap:urls`, `runtime:share_card:targets`, `runtime:page:seo`, `runtime:page:records`, `runtime:compile:content_components` | `Plugins.SitemapUrls`, `ProductShareCard`, `PageSeo`, `PageRecords`, `PublicClasses` | public pages like Blog |
| the CMS's mail notices, `web:request:before_site_resolve`, `failure:skip:changed` | `MailHeard`, `MailFailed`, `ResponseStatus`, `SkipChanged` | |
| `mishka_pay:credentials` | `Plugins.PayKeys` (`use MishkaPay.Credentials`) | per-site keys |

**The install plugin** (`plugins/installer.ex`): the subscription is the whole registration.

```elixir
use MishkaInstaller.Event.Hook,
  event: "installer:extension:install",
  initial: %{priority: 60, extra: [%{label: gettext_noop("File seller"),
    summary: gettext_noop("Sell digital files: …"), fields: [], nav: [%{label: gettext_noop("Store"), to: "/store"}]}]}

def call(%{key: "mishka_file_seller", site_id: site_id, ask: :install, reports: reports} = payload) do
  report = Provision.ensure!(site_id, answers, actor: actor)
  {:reply, %{payload | reports: reports ++ [report]}}
end
def call(payload), do: {:reply, payload}
```

Rules in its moduledoc:
- A site is never set up behind somebody's back; the plugin does not listen for a new site.
- The actor must hold everything: `ExtensionProvision.missing(Provision.manifest(), actor) == []`.
- A run with no actor is answered only while the CMS itself is being installed.

**`installer:seed` parts** (`plugins/seed.ex`):

```elixir
use MishkaInstaller.Event.Hook, event: "installer:seed",
  initial: %{priority: 30, extra: [
    %{id: "pages", label: gettext_noop("Store pages and components"), summary: …, envs: [:dev, :prod], default: true},
    %{id: "samples", label: gettext_noop("Sample store"), summary: …, envs: [:dev], default: true}]}

def call(%{key: "mishka_file_seller", part: part, site_id: site_id, reports: reports} = payload)
```

`pages` calls `MishkaCmsCore.Install.Extensions.install/4`. `samples` never runs in a production build (`MishkaCmsCore.Install.Seeds.production_build?/0`).

**Provision.** `MishkaFileSeller.Provision.manifest/0` returns `%{app:, bundle_path:, section:, pages:, permissions:}`. `MishkaCmsCore.Runtime.ExtensionProvision.ensure!/4` applies it: permissions, then kit components, then pages. It writes only what is missing and never updates a row.

**Oban** belongs to the host. The extension declares its queues in its app env (`oban_queues`), and the host adds them with `MishkaCmsCore.Runtime.Handlers.BootHandler.extension_queues/2`.

**Host wiring** is local and never committed: the domain in `config :mishka_cms, ash_domains: [...]`, `<Ext>Web` in `config :mishka_cms_core, extensions: [...]`, and `mishka_dep(:<ext>, "~> …")`.

### 2.5 Routes

`MishkaFileSellerWeb.Routes` has `@behaviour MishkaCmsCore.ExtensionRouter`:
- `routes(:admin)`: `{:live, "/file-seller/orders", …Dashboard.Order.Index, :index}`, mounted under `/admin/dashboard`.
- `routes(:public)`: only actions (`POST <prefix>/buy`).
- `routes(:api)`: webhooks, signed links and the JSON API (`/webhooks/file_seller/stripe/:site_id`). It sits behind `ExtensionGatePlug` (404 when the extension is off for the site) and has no CSRF check and no session.
- `:admin_standalone` also exists.

### 2.6 Admin pages with mishka_gervaz

A page uses `use MishkaCmsCore.ExtensionLiveView` and `on_mount {MishkaCmsCore.LiveUserAuth, {:require_permission, SidebarMenu.permissions("file_seller.orders")}}`. The table is `<.live_component module={MishkaGervaz.Table.Web.Live} resource={…} current_user={@current_user} url_state={@url_state} />`; the form is `MishkaGervaz.Form.Web.Live` inside `<.modal>`.

**Table example** (`resources/coupon.ex`, shortened, real DSL):

```elixir
mishka_gervaz do
  table do
    identity do name :coupons; route "/admin/dashboard/file-seller/coupons"; stream_name :coupons end
    source do
      actions do read {:master_read, :read}; get {:master_read, :read} end
      preload do always [:product_titles, :used, :standing]; master [:site] end
    end
    columns do
      column_order [:code, :site, :off, :works_for, :used, :until, :state]
      column :site do static true; requires [:site]; visible &SiteCell.shown?/1; render &SiteCell.cell/2 end
      default_sort inserted_at: :desc
    end
    filters do
      filter :search, :text do fields [:code] end
      filter :state, :select do apply &MishkaFileSeller.Coupons.standing_filter/3; options [...] end
    end
    realtime do
      prefix "file_seller_coupon"
      visible fn record, user -> is_nil(user.site_id) or record.site_id == user.site_id end
      also MishkaFileSeller.Order, prefix: "file_seller_order", rows: &MishkaFileSeller.Coupons.of_order/1
    end
    pagination do type :load_more; page_size 20 end
    url_sync do mode :bidirectional; params [:filters, :sort, :page, :search]; prefix "coupons" end
    empty_state message: dgettext_noop("mishka_gervaz", "No coupon matches"), icon: "hero-ticket"
    presentation do
      template MishkaFileSellerWeb.Templates.CouponRows
      ui_adapter MishkaCmsCoreWeb.UIAdapters.Admin
      features [:paginate]
    end
  end
end

pub_sub do
  module Application.compile_env!(:mishka_cms_core, :endpoint)
  publish_all :create, ["file_seller", :site_id, "coupons"]
  publish_all :create, ["file_seller_coupon", [nil, :site_id], "created"]
end
```

**Form in `:tabs` mode** (`resources/coupon_form.ex`): a resource with `data_layer: Ash.DataLayer.Simple`, the area's policy fragment, and

```elixir
mishka_gervaz do
  form do
    presentation do ui_adapter MishkaFileSellerWeb.FormAdapter end
    identity do name :coupon_form end
    layout do
      mode :tabs
      navigation :free
      step :discount do groups [:discount]; ui do label fn -> dgettext("mishka_gervaz", "The discount") end end end
      step :limits do groups [:limits] … end
    end
    groups do group :discount do fields [:site_id, :code, :kind, :value, :scope, :product_ids] end … end
    fields do
      field :site_id, :relation do resource MishkaCmsCore.Runtime.Site; mode :search; show_on :create … end
      field :existing, :choice_cards do options fn -> [...] end end
    end
  end
end
```

**Form in `:wizard` mode** (`resources/paypal_wizard_form.ex`):
- `layout do mode :wizard`, with three `step`s, each with `groups [...]`.
- `notice :rest_app do position :before_submit; only_steps [:start] … end`
- `source do actions do create :connect … end end`
- `submit do create label: …, loading_label: … ; cancel active: false end`

Other real ones: `product.ex` (seven steps, `mode :tabs`), `product_version.ex`, `evidence_form.ex`. gervaz layouts are `:standard`, `:wizard` and `:tabs` (`E/mishka_gervaz/usage-rules/form/layout.md`); in wizard or tabs mode every field must be in a group.

**Custom pieces in an extension**
- **Table template:** `MishkaFileSellerWeb.Templates.CouponRows` (`use MishkaFileSellerWeb.TableTemplate`, `def name, do: :coupon_rows`); about 35 templates sit in `lib/mishka_file_seller_web/templates/`. The other reference is Blog's `MishkaBlogWeb.Templates.PostCard` (`use MishkaGervaz.Table.Behaviours.Template`) with `MishkaCmsCoreWeb.Templates.CardChrome`.
- **UI adapter:** `MishkaFileSellerWeb.FormAdapter` (`use MishkaGervaz.Behaviours.UIAdapter, fallback: MishkaGervaz.UIAdapters.Tailwind`). It is named on each form resource, not on the domain, because the domain compiles after its resources.
- **Custom field type:** `lib/mishka_file_seller_web/fields/plain_text.ex`.
- **Guides:** `E/mishka_gervaz/usage-rules/customization/{table-templates,form-templates,ui-adapters,overrides,types}.md`.

### 2.7 Public pages: kit components plus installer-made CMS pages

Owner rule of 2026-11-20 (in `E/mishka_file_seller/AGENTS.md`): a page a visitor sees is never a `routes(:public)` LiveView. `MishkaFileSeller.Kit` and `Provision` do it this way:
- One bundle, `priv/cms_ui_kits/mishka_file_seller.json`, format `mishka.ui_kit.bundle.v3`, with 16 components (`file-seller-product-card`, `-product-grid`, `-pricing-table`, `-buy-button`, `-account-library`, `-checkout-thanks`, …). The page builder shows them as the group "File seller".
- Each attribute carries what the Inspector reads: `opts.label`, `opts.group`, `opts.labels`, `opts.choices` (`file_seller:products`, answered by `Plugins.BuilderChoices`).
- The installer writes CMS pages that hold them: `/store`, `/buy/:slug`, `/account/library`, `/checkout/thanks`, …
- A page says what it is in its `extra` (`"record" => "file_seller:library"`), so links find it wherever the owner moved it (`MishkaFileSeller.Pages.path/4`). A page is never updated or overwritten.
- Account pages carry `"signed_in_only" => true`.
- A kit upgrade keeps owner edits (`UiKitUpgrade` in core). Plugins add components on `file_seller:kit:components`.
- Components that depend on the buyer are never cached. Live ones follow PubSub through `Plugins.BuyerLive`; a component has no `handle_info`.

### 2.8 Settings per site

`settings:register` plugins append `MishkaCmsCore.Settings.define/3` maps (`plugins/store_settings.ex`):

```elixir
Settings.define("file_seller.store_name", :string,
  default: "", category: "file_seller", group: gettext_noop("General"), scope: :site,
  permission: Permissions.name(:settings), source: :plugin, label: gettext_noop("Store name"), …)
```

- Read with `MishkaCmsCore.Settings.get(key, default, site_id)`: ETS cache, site value, then global, then default.
- An admin's write goes through `Settings.put_as/4`.
- A `:secret` setting is stored sealed (`Settings.secret/2`, `secret_hint/2`, `seal/2`, `open/2`).
- `MishkaFileSeller.StoreSettings` is a table-less resource (Simple data layer) that only records settings acts in the event log.

### 2.9 Permissions

`MishkaFileSeller.Permissions` writes the names once: `admin:dashboard:file_seller:<area>` and `admin:dashboard:file_seller:*`. It offers `name/1`, `names/0`, `may?/2` and `definitions/0` (the pairs the provision creates). The policies, the sidebar and the provision all read from it.
- Admin JSON:API names would be `admin:api:<ext>:<area>`; file seller has none yet.
- Each page's gate is declared in `SidebarMenu`: `nav: false` for pages that are not links, `mark:` for the entry they light, `parent:` for nesting, `count_label:` for a live count.
- A page left out is refused by `MishkaCmsCore.Sidebar.PageGuard`.

### 2.10 Gettext

- `use Gettext, backend: MishkaCmsCore.Gettext` everywhere, and `use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext` on the domain and each gervaz resource.
- Labels are `gettext_noop(...)` in descriptors and `dgettext("mishka_gervaz", …)` in gervaz DSL.
- A site translates in its own backend, named once (`config :mishka_cms_core, :gettext_backend, …`); `mix mishka_cms_core.gettext.collect` gathers the words.
- No extension ships translations.

### 2.11 Database rules (file_seller AGENTS.md, "The database's own rules")

- Every foreign key leads an index.
- Check constraints carry a plain-sentence `message:`.
- Append-only tables are kept so by trigger.
- Structured maps go through `guardedstruct do auto_wire true`.
- Every tracked resource writes its creates, updates and destroys to the extension's `EventLog` (ash_events), with sensitive values redacted.
- Migrations come only from `mix ash.codegen`.

---
