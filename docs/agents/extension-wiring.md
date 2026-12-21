# Extension wiring: how Mishka Commerce joins Mishka CMS

Mishka Commerce is a Mishka CMS extension like `mishka_document` and `mishka_blog`. Today it is an
empty project; stage C0 (#4) builds what this page describes. It will have:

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

The first three exist; the rest arrive with C0 and the stages after it.

```
lib/mishka_commerce.ex                      MishkaCommerce: the Ash domain (gains MishkaGervaz.Domain
                                            and MishkaGervaz.Messages in C0)
lib/mishka_commerce/application.ex          plugins/0 + start/2 (below)
lib/mishka_commerce/repo.ex                 AshPostgres.Repo; installed_extensions matches the host's
lib/mishka_commerce/provision.ex            manifest/0 + ensure!/3 through ExtensionProvision
lib/mishka_commerce/permissions.ex          the permission names, admin:dashboard:commerce:<area>
lib/mishka_commerce/events.ex               every "commerce:*" event name, written once
lib/mishka_commerce/plugin_run.ex           the one way a "commerce:*" event is fired (#4)
lib/mishka_commerce/plugins/                the hooks (use MishkaInstaller.Event.Hook)
lib/mishka_commerce_web/routes.ex           @behaviour MishkaCmsCore.ExtensionRouter
lib/mishka_commerce_web/sidebar_menu.ex     "sidebar:menus": the menu and every page's gate
lib/mishka_commerce_web/live/admin/dashboard/<page>/index.ex + index.html.heex
lib/mishka_commerce_web/templates/          custom mishka_gervaz templates
test/support/                               the test router, endpoint, DataCase
```

A **hook** is a `use MishkaInstaller.Event.Hook` module; a **plugin**, in the admin's words, is what a
store owner switches on the Extend page (`GLOSSARY.md`). Every hook is listed in
`Application.plugins/0`.

## 1. The application: every hook in one list

```elixir
defmodule MishkaCommerce.Application do
  use Application

  # Sets a store up on a site when an admin asks for it (`installer:extension:install`).
  @provision [MishkaCommerce.Plugins.Installer]
  # The entry in the admin sidebar (`sidebar:menus`).
  @sidebar_menus [MishkaCommerceWeb.SidebarMenu]
  # One group per event, each with a comment naming it.

  @doc "Every mishka_installer plugin this extension ships; one left out never registers."
  @spec plugins() :: [module()]
  def plugins, do: @provision ++ @sidebar_menus

  @impl true
  def start(_type, _args) do
    Supervisor.start_link(plugins(), strategy: :one_for_one, name: MishkaCommerce.Supervisor)
  end
end
```

Rules:

- A hook works only once it is in `plugins/0`.
- Group the hooks by the event they listen on, with one comment per group.
- Oban and its queues belong to the host (`AshOban.config/2` over the host's `:ash_domains`). The
  extension never starts Oban.

## 2. Routes: `MishkaCommerceWeb.Routes`

```elixir
defmodule MishkaCommerceWeb.Routes do
  @behaviour MishkaCmsCore.ExtensionRouter

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce", MishkaCommerceWeb.Live.Admin.Dashboard.Overview.Index, :index},
      {:live, "/commerce/orders", MishkaCommerceWeb.Live.Admin.Dashboard.Order.Index, :index}
    ]
  end

  def routes(:api), do: []
  def routes(_), do: []
end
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

```elixir
use MishkaInstaller.Event.Hook, event: "sidebar:menus", initial: %{priority: 50}

@items Enum.map(
         [
           %{extension: :mishka_commerce, key: "commerce", label: gettext_noop("Commerce"),
             icon: "hero-shopping-bag", path: "/admin/dashboard/commerce",
             module: MishkaCommerceWeb.Live.Admin.Dashboard.Overview.Index,
             group: "plugins", order: 40, permissions: @any_area,
             credit_name: "Mishka Commerce", credit_url: "https://mishka.tools/cms/extensions/commerce"},
           %{extension: :mishka_commerce, key: "commerce.order", label: gettext_noop("One order"),
             path: "/admin/dashboard/commerce/orders/:id",
             module: MishkaCommerceWeb.Live.Admin.Dashboard.Order.Show,
             nav: false, permissions: @order}
         ],
         &MishkaCmsCore.Sidebar.Item.new!/1
       )

def permissions(key), do: MishkaCmsCore.Sidebar.permissions(@items, key)

@impl true
def call(%{items: items} = data), do: {:reply, %{data | items: items ++ @items}}
```

- The menu of #3 has one entry, Commerce, and two levels under it, with counts on Orders and
  Products. It appears under **Plugins**.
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

## 4. Install on a site: `Plugins.Installer` + `Provision`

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
| `dashboard:widgets` | the Overview cards, which are widgets of the CMS dashboard |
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
3. A new hook goes into its group in `Application.plugins/0`, with a comment naming the event.
4. Install is idempotent and runs only on an admin's request.
5. The host's config lines for Commerce stay local; only the extension's own files are committed.
6. The test host in `test/support/` mirrors the CMS router and pipelines, so tests exercise real
   tenancy and permissions.
