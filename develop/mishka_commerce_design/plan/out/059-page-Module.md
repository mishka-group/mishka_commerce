Page: One plugin: one plugin: what it adds, its settings, its runs
---
Part of #15, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner opens one plugin to see what it adds and where, which slots and server events it uses, what it may read and write, how it ran in 30 days, and to change its settings for their store. A master also turns it off in every store, updates it or removes it. A plugin of the library that is not installed opens the same page as a preview before installing. It replaces the app detail page of the shop platforms people know.

## Where it sits
- Menu: not a menu link; it lights "Extend".
- Route: `/admin/dashboard/commerce/extend/:id` (the id is the plugin key, such as `labels`).
- Breadcrumb: "Commerce" (#23), "Extend" (#58), then the plugin name.
- Opens it: a row, a library card or a health row of #58; "Open Mishka Automation" on #57; the phone page #69.
- Opens from it: each piece it adds opens its page; each slot links to the pages it is drawn on; "For developers" opens #60; a "cannot be turned off" line opens #44 or #28; "All plugins" opens #58.
- Permission: `admin:dashboard:commerce:extend`. Turning off everywhere, update, install and remove also need a master.

## What it holds
1. Store pick (`<storepick/>` of #3) for a master in All stores: the store whose switch, settings and health show.
2. Not found: "This plugin is not found", "It may have been removed from the library, or the link is an old one.", button "All plugins".
3. Preview banner (not installed): "<plugin> is not installed", what follows below, and the price. For an enterprise plugin: set up together with Mishka.
4. Head card: icon, what it does, kind pill, maker, version, package name, price, "Commerce needs it" for Mishka Pay, and when busy a lock line "It cannot be turned off in <store> now. <reason>" with a link. On the right the switch for this store: "Always on", "On in <store>" or "Off in <store>", with "Buyers and the team see what it adds", "Its pieces are hidden here" or "Cannot be turned off now".
5. Four tiles (installed only): Runs in 30 days ("New" a moment after install), Errors (count, percent of runs; red at 0.5% or more), Average time of a run (with the part of it spent at the checkout), Plugs in at (slots plus events).
6. Card "What it adds": one card for each piece (kind, what, the page it lives on); a press opens that page.
7. Card "Slots it fills": columns Slot (name), What goes there, Page (links to each page it is drawn on). Foot: "N slots in M places", and "Show the slots on the pages". A plugin with no slot says it works through its events.
8. Card "Events it listens to": columns Event, When, What it may do. Foot: a plugin slow or failing at an event is skipped for that order and the error is kept; link "For developers".
9. Card "Settings in <store>" with the plugin mark: switches, and one card for each number setting (title, value with unit, note) that opens a small form. When the plugin is off here: "The settings are kept and are used again when it is turned on." A preview shows the starting values instead.
10. Card "On in each store" (master, installed): each store with "always on", "on, N runs in 30 days" (and "in use"), or "off", and its switch.
11. Card "What it may read and write": each right with its kind (Reads, Writes, Keeps, Reaches out). A note: nothing else is open to it, and what it reads and writes is in Activity with the order it was for.
12. Card "Health, 30 days" (installed): a pill (New, Off here, Fails often, Running well), a bar for each day of runs, and lines: Runs, Failed, Average time of a run, Added to the checkout, When it fails ("It is skipped for that order").
13. Card "Versions": a pill (Up to date, "<version> is out", "Newest <version>"), what is new with "Update to <version>" when one waits, and lines: Installed, Package (self-hosted: the dependency line such as `{:mishka_parcel_labels, "~> 2.0"}`; Cloud: the package name), Comes from (Hex or the library of Mishka Cloud), Looked for updates, Needs (the lowest Commerce version).
14. Slot `commerce:module:side`.
15. Card "Turn off or remove" (installed): "Off in every store" with "Turn off", and "Remove from the install" with "Remove".

## Tabs and filters
None. Import / Export is the export of this plugin (`<io1/>`), columns Setting, Value, Slot, Event, May do, Version.

## Forms
The settings form is made from the plugin's own settings struct, kept for each store. Switches save at once with a toast and Undo. A number setting opens:

**<setting title>** (standard form in a drawer; submit "Save"). Sub: the note and "For <store> only."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| <setting title> | number with its unit | yes | Whole number between the smallest and largest the plugin gives. Help: "A whole number from <min> to <max>. <plugin> starts with <default>." |
Save: "<title>: <value> now." with Undo; the same value gives "<title> stays at <value>."

Examples the plugins bring (each store sets its own):
| Plugin | Setting | Kind, default, limits |
| --- | --- | --- |
| Mishka Pay | Keep the payment log for | number, 90 days, 30 to 365 |
| Mishka Automation | Workflow runs in one hour, at most | number, 600, 50 to 5000 |
| Mishka Automation | Run workflows for test orders too; Tell the team when a workflow fails | switches, off; on |
| Parcel labels | Ask the courier again when a parcel is quiet for | number, 48 hours, 6 to 168 |
| Warehouse | Orders in one walk, at most | number, 12, 1 to 60 |

**Install** (preview of a library plugin, master): as on #58; in one store a confirm, in All stores a form "Turn it on in" with the stores.

## Actions
- Store switch: as on #58, with the same refusals while busy and Undo.
- Update to <version>: confirm, master only.
- Install / Talk to Mishka: master only.
- Turn off (every store): confirm "Turn <plugin> off in every store?" ("It is on in N stores now. What it adds leaves the pages and the shop of each one. It stays installed and every store keeps its settings."). Refused while busy in any store, naming each store and why. Toast with Undo.
- Remove: confirm "Remove <plugin>?" ("It leaves every store: its slots are emptied and its events are no longer heard. The settings of each store are kept for 30 days, in case you install it again. Orders, buyers and money are not touched."), the person types the plugin name to go on. Refused for Mishka Pay and while busy.
- Show the slots on the pages: as on #58.
- A store admin pressing a master action gets "Only the owner of this install, a master user of the CMS, can do this."

## States
- Loading: skeleton head and cards.
- Not found and preview, as above.
- Status pill of the head: On, Off here, Update waits, Not installed, Not found.
- Off in this store: the slots card says they are empty here; health says nothing ran here.
- Store admin: no "On in each store"; turn off and remove explain that the owner does them.
- All stores: the master picks the store whose switch and settings show; "On in each store" covers all.

## Live
- `commerce:<store>:plugins`: a switch, an update or a failure changes the head, the tiles, the health card and "On in each store".

## Rules
1. Settings belong to one store; another store using the plugin has its own.
2. A number setting is a whole number within the plugin's limits.
3. Mishka Pay cannot be turned off or removed.
4. A plugin cannot be turned off or removed while work that needs it is under way.
5. Remove keeps the settings of each store for 30 days and touches no order, buyer or money.
6. A plugin may read and write only what it was given at install; every read and write is in Activity.
7. A plugin that fails at an event is skipped for that order.
8. Only a master turns a plugin off everywhere, updates, installs or removes it.

## Data
- Reads: the plugin from mishka_installer (status, version, package), its slots and events, its rights, its settings per store (`Settings.define/3` keys of the plugin), run and failure counts per day and store (the same source as #58), the busy check.
- Writes: the store switch and settings through `Settings.put_as/4`; turn off everywhere; remove; update.
- Aggregates: runs, failures, average time and checkout time over 30 days, one grouped read by day.

## How to build it
- Shape: detail template with a settings form made from the plugin's own settings struct (a guarded_struct of the plugin, drawn as a gervaz standard form); switches save one by one.
- `assign_async` for health and versions; the head and settings load first.
- About four queries: plugin and switches, settings, health by day, the busy check.
- Plugin point `commerce:module:side`: a plugin adds a card of its own (licence, change log, support); it gets `%{plugin, site_id}` and returns a component.
- Settings changes, turn off everywhere, update and remove write to Activity with the person.
- Tests: settings per store kept apart, number limits, switch refusals while busy, Mishka Pay locked, remove asks for the name and keeps settings 30 days, preview of a library plugin, not found state, master only actions refused for a store admin, health numbers equal to #58.

## Depends on
- Stage #15; #22 for the Automation plugin's pieces.
- Pages: #58, #57, #60, #44, #28, #69.

## Decisions taken in the design
- A library plugin opens this page as a preview before install.
- Remove asks to type the plugin name.
- Settings of a removed plugin are kept 30 days.
- Number settings open a small form; switches save at once.
- The health card shows runs per day for 30 days.
- Open: the page has no form for a text or choice setting; only switches and whole numbers exist.

## Done when
- [ ] A setting changed in one store does not change in another.
- [ ] A number out of its limits is refused with the plain message.
- [ ] A busy plugin refuses to turn off and names the work and store.
- [ ] Remove asks for the name, empties the slots and keeps orders.
- [ ] A library plugin shows its preview and installs for a master only.
- [ ] Health numbers match #58.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
