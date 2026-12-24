# Extension wiring: how Mishka Commerce joins Mishka CMS

Mishka Commerce is a Mishka CMS extension like `mishka_document` and `mishka_blog`. It has:

- a `_web` side with its own routes;
- admin pages under `/admin/dashboard/commerce`;
- one entry "Commerce" in the admin sidebar, with the menu of #3 under it;
- an install button for each site.

All of these are mishka_installer plugins or core behaviours. The host and core never name this
extension, so removing the package removes everything it added. Read this page before adding a
page, a route, a menu entry or a plugin. Paths are in the `__extensions/` folder of the CMS checkout.

## Files to copy from

| Part | Copy from |
|---|---|
| Application and the `plugins/0` list | `mishka_document/lib/mishka_document/application.ex` and `mishka_blog/lib/mishka_blog/application.ex` (many events, grouped and commented) |
| Routes | `mishka_document/lib/mishka_document_web/routes.ex`; core's `MishkaCmsCore.ExtensionRouter` moduledoc |
| Sidebar and page permissions | `mishka_document/lib/mishka_document_web/sidebar_menu.ex`; `MishkaCmsCore.Sidebar`, `MishkaCmsCore.Sidebar.Item` |
| Install on a site | `mishka_document/lib/mishka_document/plugins/installer.ex` and `provision.ex`; `MishkaCmsCore.Runtime.ExtensionProvision`, `MishkaCmsCore.Install.Extensions` |
| An admin page | `mishka_document/lib/mishka_document_web/live/admin/dashboard/tag/` (`index.ex` + `index.html.heex`); `MishkaCmsCore.ExtensionLiveView` |
| A custom gervaz list | `mishka_blog/lib/mishka_blog_web/templates/post_card.ex`; `MishkaCmsCoreWeb.Templates.CardChrome` |
| Domain and repo | `mishka_document/lib/mishka_document.ex`, `repo.ex` |
| Dashboard cards | `mishka_blog/lib/mishka_blog/dashboard/widgets/`; `MishkaCmsCore.Dashboard.Widget` |
| The test host | `mishka_document/test/support/` (`router.ex`, `endpoint.ex`, `conn_case.ex`, `data_case.ex`, `factory.ex`) |
| A settings tab and a seed | `mishka_blog/lib/mishka_blog/plugins/blog_settings.ex`, `plugins/seed.ex` |
| Top bar, status, checks, activity | the core's moduledocs, each with an example: `MishkaCmsCore.Layouts.TopbarNeeds`, `Layouts.TopbarSearch`, `Layouts.SidebarStatus`, `Install.DoctorChecks`, `Activity.Behaviours.UnionSource` |

## The modules

```
lib/mishka_commerce.ex                      MishkaCommerce: the Ash domain, made of each area's fragment
lib/mishka_commerce/application.ex          plugins/0 + start/2 (below)
lib/mishka_commerce/area.ex, areas.ex       what an area adds, and the areas folded into one answer each
lib/mishka_commerce/<area>/area.ex          the area's plugins, routes, menu entries, settings
lib/mishka_commerce/<area>/domain.ex        the area's resources, a Spark fragment of the domain
lib/mishka_commerce/repo.ex                 AshPostgres.Repo; installed_extensions matches the host's
lib/mishka_commerce/provision.ex            manifest/0 + ensure!/3 through ExtensionProvision
lib/mishka_commerce/permissions.ex          the permission names, admin:dashboard:commerce:<area>
lib/mishka_commerce/events.ex               every "commerce:*" event name, written once
lib/mishka_commerce/plugin_run.ex           the one way a "commerce:*" event is fired
lib/mishka_commerce/plugin.ex, plugin/      how a plugin kind is built, and the kinds
lib/mishka_commerce/hooks/                  the hooks that belong to no one area
lib/mishka_commerce_web/routes.ex           @behaviour MishkaCmsCore.ExtensionRouter, folded from the areas
lib/mishka_commerce_web/sidebar_menu.ex     "sidebar:menus", folded from the areas
lib/mishka_commerce_web/parts/<area>/       page parts, such as a section of the Settings page
lib/mishka_commerce_web/live/admin/dashboard/<page>/index.ex + index.html.heex
test/support/                               the test router, endpoint, DataCase, ConnCase
```

**To add something, write it in your area's `area.ex`**: a hook, a page, a menu entry or a setting goes
in that module's callback, a resource in the area's `domain.ex`. No shared file changes.

A **hook** is a `use MishkaInstaller.Event.Hook` module; a **plugin**, in the admin's words, is what a
store owner switches on the Extend page (`GLOSSARY.md`). Every hook is listed in
`Application.plugins/0`.

## 1. The application: every hook in one list

`MishkaCommerce.Application.plugins/0` is the hooks of `lib/mishka_commerce/hooks/` and the sidebar menu,
then `MishkaCommerce.Areas.plugins/0`: what each area's `plugins/0` lists. The supervisor starts them
all, next to the process group plugins run in.

Rules:

- A hook works only once it is in its area's `plugins/0`.
- Oban and its queues belong to the host (`AshOban.config/2` over the host's `:ash_domains`). The
  extension never starts Oban.

## 2. Routes: `MishkaCommerceWeb.Routes`

An area answers its routes from its `routes/1`, and `MishkaCommerceWeb.Routes` folds them (the orders of these examples come
with their lane):

```elixir
# lib/mishka_commerce/orders/area.ex
@impl true
def routes(:admin) do
  [{:live, "/commerce/orders", MishkaCommerceWeb.Live.Admin.Dashboard.Order.Index, :index}]
end

def routes(_type), do: []
```

- **`:admin`:** mounted under `/admin/dashboard` in the host's live session, behind sign-in.
- **`:admin_standalone`:** an admin page without the dashboard frame.
- **`:public`:** site pages. Commerce has none: its shop pages are installer-made CMS pages (#1), and
  its public routes are for actions only.
- **`:api`:** what is not a page, such as a payment provider's webhook or a JSON endpoint:
  - it goes behind `ExtensionGatePlug`, so a site that switched the extension off answers 404;
  - it has no CSRF check and no session, so a `POST` route checks its own signature;
  - a path that claims an address the host owns fails to compile.

## 3. The sidebar: `MishkaCommerceWeb.SidebarMenu`

The areas' `menu/0` entries, folded in the order of `MishkaCommerce.Areas.all/0`:

```elixir
@impl true
def menu do
  [
    %{key: "commerce.orders", parent: "commerce", label: gettext_noop("Orders"),
      path: "/admin/dashboard/commerce/orders",
      module: MishkaCommerceWeb.Live.Admin.Dashboard.Order.Index, order: 20,
      permissions: ["admin:dashboard:commerce:order"]},
    %{key: "commerce.order", label: gettext_noop("One order"),
      path: "/admin/dashboard/commerce/orders/:id",
      module: MishkaCommerceWeb.Live.Admin.Dashboard.Order.Show, nav: false,
      permissions: ["admin:dashboard:commerce:order"]}
  ]
end
```

The row "Commerce" itself is declared by `MishkaCommerce.Store.Area`.

- The menu of #3 has one entry, Commerce, and two levels under it, with counts on Orders and
  Products. It appears under **Plugins**.
- **Where an entry goes**: `parent:` is the entry of #3's table it stands under (`"commerce.products"` for Stock), and
  `order:` its place among its siblings. `areas_test.exs` holds that table with the key of every entry, built or not:
  an entry under another parent, in another order or with a key the table does not have fails.
- A page under a parent the reader may not open moves up, in the parent's place (core after 0.0.10). So a page asks
  for its own permission alone, never for its parent's too.
- A page that is not a menu link (one order, one product) is still declared, with `nav: false`, and
  lights the entry it belongs to. This is the one place its gate is written down.
- Each page reads its own gate from here:

  ```elixir
  on_mount {MishkaCmsCore.LiveUserAuth,
            {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.order")}}
  ```

- The main link carries the union of the areas below it.
- Permission names follow `admin:dashboard:commerce:<area>`, plus `admin:dashboard:commerce:*`
  for the whole extension on the dashboard. The areas are in #4
  (catalogue, stock, order, refund, delivery, ...). For the admin JSON:API the CMS uses the same names
  under `admin:api:`.

## 4. Install on a site: `Hooks.Install` + `Provision`

- **The installer plugin.** It subscribes to `installer:extension:install` with
  `extra: [%{label:, summary:, fields: []}]`. That subscription is the whole registration: the
  install wizard and each site's install button find the extension through it.
  - It answers only `%{key: "mishka_commerce", ask: :install, site_id:}`, and hands every other
    payload on untouched.
  - It puts its report in `:reports`. It never replies with the report, because every plugin on this
    event sees every call.
  - The actor rides on the payload, and `ExtensionProvision.missing(manifest, actor)` must be empty.
    With no actor, it answers only while the CMS itself is being installed.
- **A site is never set up behind anyone's back.** Commerce is installed only when an admin asks
  for it. It never listens for a new site being created.
- **`MishkaCommerce.Provision.manifest/0`.** It returns
  `%{app:, section:, permissions: [{name, description}], …}` plus pages, components and a snippet,
  for the shop.
- **`MishkaCommerce.Provision.ensure!/3`.** It runs through
  `MishkaCmsCore.Runtime.ExtensionProvision`:
  - permission names first, then components, then pages;
  - it writes only what is missing and never updates a row, so a second run changes nothing;
  - it returns a report the admin reads.
- **Seeds.** `installer:seed` adds the parts `pages` and `samples`; samples never ship in a production
  build (#4).

## 5. An admin page

```elixir
defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Order.Index do
  use MishkaCmsCore.ExtensionLiveView   # LiveView, CoreComponents, gettext, path/2, embed_templates

  @impl true
  def mount(_params, _session, socket), do: {:ok, assign(socket, page_title: gettext("Orders"), url_state: nil)}

  @impl true
  def handle_params(params, uri, socket),
    do: {:noreply, assign(socket, :url_state, MishkaGervaz.Table.Web.UrlSync.decode(params, uri, MishkaCommerce.Order))}
end
```

- In `index.html.heex`:
  - the table is `<.live_component module={MishkaGervaz.Table.Web.Live} resource={…}
    current_user={@current_user} url_state={@url_state} />`;
  - the form is `MishkaGervaz.Form.Web.Live` inside `<.modal>`.
- Live updates:
  - a master user subscribes to `"<thing>:<event>"`;
  - a site user subscribes to `"<thing>:<site_id>:<event>"`;
  - the page subscribes only when `connected?/1`.
- Every link goes through `path(@socket, "/admin/dashboard/commerce/…")`, and every control has a
  `data-testid`.

## 6. Turning it on in the host (local only, never committed)

- **`config/config.exs`:**
  - `MishkaCommerce` goes in `config :mishka_cms, ash_domains: [...]`;
  - `MishkaCommerceWeb` goes in `config :mishka_cms_core, extensions: [...]`, which is read for
    `<Web>.Routes`.
- **`mix.exs`:** `mishka_dep(:mishka_commerce, "~> …")`, so the checkout under `__extensions/` is
  used when it is there.
- **In this repo's `mix.exs`:** `mishka_dep(:mishka_cms_core, …)`, `mishka_dep(:mishka_gervaz, …)`,
  `mishka_dep(:mishka_installer, …)`, with the same `mishka_dep/3` helper the other extensions use.

## 7. CMS events Commerce listens on (#4)

| Event | For |
|---|---|
| `settings:register` | the Commerce settings |
| `dashboard:widgets` | nothing of ours. The cards of the Overview are widgets of a board of its own, on `commerce:overview:cards` ([numbers.md](numbers.md)) |
| `topbar:needs` / `topbar:search` | what needs a person in the bell; orders, products and customers in the search |
| `sidebar:status` | what is wrong (a failed payout, a plugin that fails) |
| `doctor:checks` | the "check and repair" window |
| `activity:sources` | important events on the Activity page |

Its own events are `commerce:*`, listed on #3 (AGENTS.md, rule 26).

## Rules

1. Nothing in core or the host names Commerce. Every link, page, setting and card is a plugin, so
   removing the package removes it all.
2. A new page means a route in `Routes`, an item in `SidebarMenu` (`nav: false` if it is not a
   link), and `on_mount` reading its gate from `SidebarMenu.permissions/1`.
3. A new hook goes into its area's `plugins/0`; one that belongs to no area into `MishkaCommerce.Application`.
4. Install is idempotent and runs only on an admin's request.
5. The host's config lines for Commerce stay local; only the extension's own files are committed.
6. What changes a line of the sidebar's status card calls `MishkaCmsCore.Layouts.SidebarStatus.changed/1` with the site once
   the change is committed (`Ash.Changeset.after_transaction/2`, as `sidebar/3` of `lib/mishka_commerce/store/store_profile.ex`). Before
   the commit the card reads the old row and keeps it.
7. The test host in `test/support/` mirrors the CMS router and pipelines, so tests exercise real
   tenancy and permissions.
