Research 4 of 5: the CMS services to reuse and the plugin points of mishka_installer.

Issue numbers of other repos are written "no. N" so they do not link to issues here.

## 3. CMS services an extension must reuse (`E/mishka_cms_core/lib/mishka_cms_core/`)

| Service | Module(s) | How an extension uses it |
|---|---|---|
| Activity | `MishkaCmsCore.Activity.*` | no "write a log line" call exists; see below |
| Notification centre | `MishkaCmsCore.Notify` | `Notify.deliver/2` |
| Dashboard widgets | `MishkaCmsCore.Dashboard.Widget` | plugin on `dashboard:widgets` |
| Mailer | `MishkaCmsCore.Mail` | `Mail.email/2 \|> Mail.deliver/2` |
| Users, permissions | `MishkaCmsCore.Accounts.User`, `Permission`, `UserPermission`, `Accounts.Checks.AccessPermissions` | policy check, `match?/3` |
| Site switch (master) | `MishkaCmsCore.Accounts.AdminSite` | `on_mount MishkaCmsCore.Accounts.AdminSite` |
| Search | `MishkaCmsCore.Layouts.TopbarSearch` | plugin on `topbar:search` |
| Bell "what needs you" | `MishkaCmsCore.Layouts.TopbarNeeds` | plugin on `topbar:needs` |
| Languages | `MishkaCmsCore.Runtime.Languages`, `MishkaCmsCore.LanguageEditions`, `MishkaCmsCore.Localized` | see below |
| Settings | `MishkaCmsCore.Settings` | section 2.8 |
| Resource events | `MishkaCmsCore.Runtime.Resources.Notifiers.PluginHook` | section 4 |

**Activity.** The log is one SQL `UNION ALL`; an entry is never inserted by hand. There are three ways in:
1. A resource with `extensions: [AshEvents.Events]` and `events do event_log MyExt.EventLog end`. File seller wraps it as `use MishkaFileSeller.Resources.Mixins.Events, ignore_actions: [...]`. Core finds every event log by itself (`MishkaCmsCore.Activity.Discovery.event_logs/0`, `Activity.Sources.EventLog`): "no per-extension wiring".
2. AshPaperTrail versions and Oban jobs are read by core's own sources.
3. Rows of the extension's own tables, in its own words:
   ```elixir
   use MishkaCmsCore.ProviderRegistry, event: "activity:sources", priority: 50
   @behaviour MishkaCmsCore.Activity.Behaviours.UnionSource
   # union_branch/1 → {sql, params}; entry_from_row/1; resources/0; sentences/0; scoped?/0
   ```
   The real one is `E/mishka_file_seller/lib/mishka_file_seller/activity.ex` (1008 lines).

A record's own story on its page comes from `MishkaCmsCore.Activity.RecordEntry`. A live refresh is `MishkaCmsCore.Activity.Behaviours.UnionSource.changed/1`. An entry may carry `link` (a local path only).

**Notification centre.**
```elixir
MishkaCmsCore.Notify.deliver(
  %{type: "blog:comment:created", title: "New comment awaiting moderation",
    link: "/admin/dashboard/blog/comments", source: "mishka_blog", metadata: %{...}},
  tenant_permissions: "admin:dashboard:blog:comment", master_permissions: "admin:dashboard:blog:comment",
  site_id: comment.site_id, actor: comment.author)
```
- Small audiences are written inline, large ones by an Oban job.
- Each type is a per-site boolean setting (`Notify.setting_key/1`, registered on `settings:register`).
- A file link is `metadata: %{"download" => true}`.
- Real calls: `mishka_file_seller/emails.ex:641`, `memberships.ex:317`.

**Dashboard widget.**
```elixir
use MishkaInstaller.Event.Hook, event: "dashboard:widgets", initial: %{priority: 60}
def call(%{widgets: widgets} = data), do: {:reply, %{data | widgets: widgets ++ [widget()]}}
def widget do
  {:ok, widget} = MishkaCmsCore.Dashboard.Widget.builder(%{id: "file-seller-revenue-today", priority: 60,
    title: gettext_noop("Revenue today"), component: {__MODULE__, :render}, permission: Scope.permission(),
    size: 1, icon: "hero-banknotes", link: "/admin/dashboard/file-seller", category: "file_seller", pubsub: [Scope]})
  widget
end
def load(user), do: %{…}        # load/2 when the widget has `config`
def render(assigns), do: ~H"<Widget.card_header … /> … <Widget.card_footer … />"
```
- Descriptor fields: `id, title, component, type, size, permission, default_hidden, icon, description, category, settings_category, link, variant, priority, pubsub, config`.
- `config` entries are `:integer`, `:boolean` or `:select`. They are stored as per-user settings, and the extension registers them in its own tab (`Widget.settings_definitions/1`, as `MishkaFileSeller.Dashboard.WidgetSettings` does).
- A trap from the moduledoc: the plugin's `initial.priority` must be 1..100, or the plugin is rejected.
- **For the Commerce Overview:** `Widget.collect/1`, `arrange/2`, `span/2`, `card/1`, `config/3` and `set_config/4` are public functions. The customize mode itself (drag, card library, hide) lives in the dashboard page (`lib/mishka_cms_core_web/live/admin/dashboard/home/index.ex` and its `.heex`), not in a shared component. File seller's Overview does not call `Widget.collect` or `arrange`. So "the Overview arranges like the CMS dashboard" probably needs a core issue to make that board reusable; I did not read the page's code in full.

**Mailer.**
```elixir
MishkaCmsCore.Mail.email(site_id, to: "ada@example.com", subject: "…", html: "<p>…</p>", text: "…")
|> MishkaCmsCore.Mail.deliver(site_id: site_id, purpose: "password_reset", about: {Order, id}, actor: user)
```
- Each site sends through its own provider (plugins, `mailer.provider`) and never borrows another site's.
- Events: `mail:deliver:before`, `mail:delivered`, `mail:failed`, `mail:not_configured`.
- `about:` puts the email in that record's Activity story.
- Email attachments are not in core.

**Users and permissions.** `AccessPermissions` is "the one matcher every policy, plug, page guard, sidebar entry, widget, setting and notification audience asks".
- In a policy: `authorize_if {AccessPermissions, permissions: ["admin:dashboard:shop:order"]}`.
- Called directly: `AccessPermissions.match?(user, %{}, permissions: [name])`.
- A master is `site_id == nil` (`MishkaCmsCore.Accounts.Helper.master_user?/1`); `*` is not master status.
- Roles as a resource: not found. Permissions are given to users through `UserPermission`.
- Customer profile fields on `User`: not in core. File seller has its own `Customer` resource tied to the user.

**Site switch.** `on_mount MishkaCmsCore.Accounts.AdminSite` hands the page the master as that site's admin when one site is picked, or leaves `site_id` nil for All sites.
- It assigns `:admin_site` and `:all_sites`.
- Functions: `AdminSite.chosen/1`, `keep/2`, `acting/2`, `master?/1`.
- The switcher component is `MishkaCmsCore.Layouts.SiteSwitcher`.
- Other open pages get `{:admin_site_chosen, chosen}`.

**Search.**
```elixir
use MishkaInstaller.Event.Hook, event: "topbar:search", initial: %{priority: 50}
def call(%{query: query, groups: groups, current_user: user} = data),
  do: {:reply, %{data | groups: groups ++ Search.groups(query, user, data[:current_site])}}
```
An empty query asks only for the placeholder, on the extension's own pages.

**Languages.**
- `MishkaCmsCore.Runtime.Languages.site/1` gives the site's list, bounded by the master's `allowed/0` and `required/0`; also `url/3` and `name/1`.
- A translated record is several rows sharing `language_group_id`; the master row has `language_group_id == id`. Admin lists collapse them with `MishkaCmsCore.LanguageEditions` through a table `on_load` hook.
- Dates and numbers: `MishkaCmsCore.Localized.date/2`, `number/2`, `compact/1`, `ago/1`.
- File seller's store pages "answer no language" (its nav link is the literal `/store`). It has no model for a catalogue in several languages, so Blog and Document are the reference for that.

---

## 4. mishka_installer: an extension's own plugin point

Source: `E/mishka_installer/lib/event/hook.ex` (release 0.1.18).

- **Declare:** there is nothing to declare. The owner of the point calls `MishkaInstaller.Event.Hook.call("shop:order:before_x", payload, opts)`. File seller writes every event name once in `MishkaFileSeller.Events` (one function per event plus one table of all events), so no name is typed twice.
- **Register:** `use MishkaInstaller.Event.Hook, event: "…", initial: %{priority: 50, depends: [Other], extra: [...]}`, implement `call/1` (or `call/2` with meta), and put the module in a supervision tree. Its `child_spec` has `restart: :transient`; a group can run under `MishkaInstaller.Event.PluginSupervisor`. Registration is an upsert stored in Mnesia.
- **Order:** by `priority`, small to large, then by name. The output of one plugin is the input of the next. Priority must be 1..100.
- **Halt:** `{:reply, state}` passes on; `{:reply, :halt, state}` ends the chain with `state`.
- **Failure:**
  - A plugin that raises, or answers another shape, stops the chain. The call answers `opts[:raised]`, or the original params.
  - `cannot_run:` is the answer for a registered plugin that is not loaded.
  - `exit` and `throw` reach the caller.
  - `call/3` runs in the caller's process; the GenServer is not on the call path.
  - Other options: `private:`, `return: true|false`, `meta:`.
- **Statuses:** `:registered`, `:started` / `:restarted`, `:stopped` (an operator's switch, which survives restarts), `:held` (a `depends` is not active).
- **Naming rule** (file seller `Events` moduledoc): `before_<verb>` is a hook whose answer is read, to change or refuse. A past tense (`file_seller:order:paid`) is a notice whose answer nobody reads.
- **Resource events for free:** add `MishkaCmsCore.Runtime.Resources.Notifiers.PluginHook` to a resource's `notifiers:`.
  - Every action then fires `"<app>:<resource>:after_<action>"` after commit.
  - Any create or update also fires `…:after_save`.
  - A master's twin fires `after_master_<action>`.
  - A listener names the event with `PluginHook.event_name(MishkaBlog.BlogPost, :publish)`.
- **Safe runner:** `MishkaFileSeller.PluginRun.call/3` runs a point in an unlinked task with a time limit. It answers `{:ok, answer}` or `{:error, :cannot_run | :raised | :exited | :timeout}`; `notify/3` is for notices. It goes through `MishkaPay.Helpers.Plugins.call/3`.
- **Provider lists** (a plugin adds itself to a list): `file_seller:storage` (`use MishkaFileSeller.Storage, id: "local"`), the same shape as mishka_pay providers and Automation's `automation:step_types`.

Real example (`E/mishka_file_seller/lib/mishka_file_seller/checklist.ex`):

```elixir
# the owner of the point
payload = %{product: product, actor: actor, site_id: site_id, refusals: []}
MishkaFileSeller.Events.product_before_publish() |> MishkaFileSeller.PluginRun.call(payload)

# another extension
use MishkaInstaller.Event.Hook, event: MishkaFileSeller.Events.product_before_publish()
def call(%{product: product} = data),
  do: {:reply, %{data | refusals: data.refusals ++ ["Legal has not signed off."]}}
```

A plugin only adds reasons. When the event cannot run, raises or times out, the publish is refused (`:checks_unavailable`, `:checks_failed`, `:checks_timeout`), "because letting it through would make a failing plugin the same as no plugin".

File seller fires about 40 events of its own, among them `file_seller:order:paid`, `…:download:before_link`, `…:tax:before_calculate`, `…:email:before_send`, `…:invoice:render`, `…:provider:methods`, `…:kit:components` and `…:mobile:bottom_bar`.

---
