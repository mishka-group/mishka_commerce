Page: Extend: the plugins of the store, each with its switch and its health
---
Part of #15, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner sees every plugin of the install, turns each one on or off for their store, sees what it adds and where, and how well it runs. The owner of the install (a master) also installs plugins from the library or from Hex or Git, and updates them. Developers see every slot on the pages and every server event a plugin can listen to. It replaces the app store and the "installed apps" page of the shop platforms people know.

## Where it sits
- Menu: "Extend" in the Commerce group, with Order flow (#28), Rules (#57), Custom fields (#56) and Developers (#60) under it.
- Route: `/admin/dashboard/commerce/extend`.
- Breadcrumb: "Commerce" (#23), then "Extend".
- Opens from it: a plugin row, a library card or a health row opens #59; a piece a plugin adds opens its page; a "cannot be turned off" line opens #44 or #28; "For developers" opens #60; a slot group opens its page.
- Opens it: the menu, the breadcrumb of #57, #59 and #60, "Open Extend" on #57, the phone page #69.
- Permission: `admin:dashboard:commerce:extend`. Install, update, remove and "Add a package" also need a master.

## What it holds
1. Four tiles: Plugins installed (with "N more in the library"), On in this store (or "On in a store" in All stores, with how many are off), Updates waiting (with the names and new versions), Slots filled ("N of M", drawn in how many places).
2. Card "Installed plugins": a switch All, On, Off, Update, each with its count. Columns: Plugin (icon, name as a link, version, kind pill "Made by Mishka", "Community" or "Enterprise", maker), What it does and what it adds (one line and chips of the pieces it adds, each a link to its page; a lock line when it cannot be turned off now, with the reason and a link), On in this store (one switch; in All stores one switch for each store with its name; a plugin Commerce needs shows a lock and "Always on"), and an "Update to <version>" button when one waits. Empty per tab: "No plugin here" with "Show all plugins". Foot: a master reads that a plugin is installed and updated once for the install and its settings are kept per store; a store admin reads that they only turn plugins on or off.
3. Card "The library": a search ("Search the library…"), a switch All, Made by Mishka, Community, Enterprise with counts, and cards: icon, name (a link to #59), maker, version, kind pill, what it does, chips of what it adds, the price ("Free", "<amount> a month" in USD, "By agreement"), and "Install" or "Talk to Mishka". In Cloud mode a line "Checked before it is listed". A store admin sees the button locked and a note that only the owner of the install installs. Empty: "Nothing in the library fits" (with the search word) or "Everything is installed", with "Show the whole library".
4. Card "Health, 30 days": a pill ("Running well" or "Look at <plugin>"), "N of M runs failed", a bar of the time each plugin adds to a checkout, a line with the total and the slowest, and a table: Plugin, Failed of runs, Time of a run, At the checkout. A row opens #59. A note: a plugin that fails is skipped for that order and Commerce goes on; each error is in Activity with its order.
5. Self-hosted only, card "Install from Hex or a Git address": two sample commands (`mix mishka.install my_plugin`, and the same with a Git address), the packages asked for that wait for the next restart (with a remove button), and "Add a package". In Cloud mode instead: card "A plugin you wrote yourself" with "How the check works". Under them the slot `commerce:extend:cards`.
6. Card "Where plugins plug in": "N of M slots filled and N of M server events listened to", and "Show the slots on the pages" (outlines every slot on every page for this person). Left, "Slots on the pages": a switch Filled, Empty, All with counts, a search, and groups by page (most slots first), each slot with its name, "Filled by <plugins>" or "Empty", the other pages it is also on, and what a plugin adds there. Ten pages show, "Show N more pages" adds six. Right, "Server events": the 18 events of mishka_installer with who listens, when it runs and what a plugin may do.

## Tabs and filters
- Installed: All, On, Off, Update (counts of the current scope).
- Library: kind switch and a search over name, maker, what it does and what it adds.
- Slots: Filled (default), Empty, All, and a search over slot name, page, what and plugin.
- Import / Export: export only (`<io1/>`), columns Plugin, Maker, Kind, Version, On in, Slots, Events, Settings; rows all or what the tab shows.

## Forms
**Install from Hex or a Git address** (standard form in a drawer; submit "Add the package"; master only). Sub: "For the whole install. Each store turns the plugin on for itself afterwards."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Package name on Hex, or the address of a Git repository | text | yes | Up to 160. A Git address is a full `https://` address of a repository. A Hex name has small letters, digits and `_`, starts with a letter, 2 to 61 characters. Not on the list already. |
| Version, tag or branch | text | no | Up to 40. Empty takes the newest. For Hex a requirement such as `~> 1.2` or `>= 1.0.0 and < 2.0.0`; for Git a tag or branch of letters, digits, dots, dashes and slashes. |
| (warning) | info | | A package from outside the library is not checked by Mishka, runs with the rights of the CMS, and is compiled at the next restart. |
Save puts it on the list: "<package> is on the list. It is compiled at the next restart of the CMS." with Undo. A package of a known plugin is not added: the toast says it is installed already, or that it is in the library, with a link to #59.

**Install <plugin>** (All stores; standard form in a drawer; submit "Install"): "Turn it on in" (stores, several, required "Pick at least one store.", all ticked), and a line of what it may do and who bills it. In one store a confirm names what it does, what it may read and write, the bill of a paid plugin, and that it is on only in this store.

## Actions
- Store switch: on or off for that store; toast "<plugin> is on in <store>." / "is off in <store>." with Undo. Refused while work needs it: Mishka Pay ("Commerce cannot take money without Mishka Pay."), Warehouse (orders waiting for their pick list), Parcel labels (parcels with its label not arrived yet), Mishka Automation (workflows of the order steps, own rules or cart reminders still on), each with a link to the page to finish it.
- Update: confirm "Update <plugin> to <version>?" with what is new, that every store gets it at once, about a minute, checkout stays open. Master only.
- Check for updates: toast with the waiting updates or "Every plugin is up to date."
- Install, Talk to Mishka (enterprise: a drawer of what it adds and may do and three steps, "Ask for a call"). Master only; a store admin gets "Only the owner of this install, a master user of the CMS, can do this."
- Show the slots on the pages: outlines slots on every page for this person; toast with a link to #26.
- Remove a package from the list (master): toast "<package> is taken off the list." with Undo.
- How the check works (Cloud): a drawer with the four checks Mishka runs on a plugin before it is listed (the code is read by a person, the tests run on a copy of a store with a full checkout, what it may do is compared with what it does, the time it adds is measured and a slow one is sent back), how a plugin of one's own is sent in, and "Send a plugin for a check" (master only).
- Show more pages in the slot list: adds six page groups each press.
- Search empty: "No plugin fits "<word>". Try a word such as gift, courier or SAP." in the library; "Nothing fits "<word>". Try the name of a page, such as Orders." in the slots.

## States
- Loading: skeleton tiles, rows and cards.
- Kind pills: Made by Mishka, Community, Enterprise. Health pill: Running well, or "Look at <plugin>" when a plugin fails in 0.5% of its runs or more.
- A plugin added a moment ago: "new, no runs yet".
- Store admin: one switch per plugin for their store; install, update and add are locked.
- All stores: one switch for each store on each row; counts cover the whole install.
- Cloud: the library is checked by Mishka; no Hex or Git card.

## Live
- `commerce:<store>:plugins`: a plugin switched, updated or failing moves its row, the tiles, the health table and the slot counts. A master in All stores listens to every store.

## Rules
1. A plugin is installed, updated and removed once for the install, by a master only.
2. Each store turns an installed plugin on or off for itself and keeps its own settings.
3. Mishka Pay is always on; Commerce cannot take money without it.
4. A plugin cannot be turned off in a store while work that needs it is under way there.
5. A plugin that fails or runs out of time at an event is skipped for that order, Commerce goes on, and the error is in Activity.
6. A package from Hex or Git is compiled at the next restart; on Mishka Cloud only checked plugins are listed.
7. A plugin that is off leaves no piece on any page.
8. Prices of paid plugins are in USD and billed by their maker, not by the store.

## Data
- Reads: the plugins of mishka_installer and their state per store (`MishkaInstaller` statuses, the store switch as a store setting), the library list, run and failure counts per plugin and store, the slot list (the plugin points named in #3), `MishkaCommerce.Events` (the server events).
- Writes: the per-store switch through `Settings.define/3`; the package list for the next restart; an update.
- Aggregates: runs, failures and checkout time per plugin over 30 days; the installed, on, update and slot counts are the shared numbers #59 and #69 also show.

## How to build it
- Shape: card list; a gervaz table with the MediaGallery template over the plugins of mishka_installer, with custom health and slot lines.
- Every card with `assign_async`; the slot list is read once from `MishkaCommerce.Events` and the registered hooks.
- Run counts come from Commerce's safe runner of plugin points (the `PluginRun` pattern of File seller), counted per plugin, store and day; one grouped read serves the health card.
- About four queries: plugins and switches, health aggregate, library, asked packages.
- Plugin point `commerce:extend:cards`: a plugin adds a card of its own (licences, support); it gets `%{site_id, master?}` and returns a component.
- The "is it busy" check is one function per plugin that a plugin answers through `commerce:extend:before_switch_off`, so a plugin says what it still has to finish.
- Tests: switch per store, All stores switches, each refusal while busy, Mishka Pay locked, install and update by a master only, Hex name and Git address checks, version checks, a known package not added twice, slot and event counts match #59, a switched-off plugin leaves no piece on a page.

## Depends on
- Stage #15; #20 for the plugin points the core must show; #22 for the Automation pieces.
- Pages: #59, #57, #28, #44, #60, #26, #69.

## Decisions taken in the design
- Install for the install, switch per store.
- A plugin cannot be switched off while it has work under way; the page says what and where.
- Mishka Pay is the one plugin that is always on.
- Health threshold for "Look at" is 0.5% failed runs.
- The slot list is read from the pages, so a new slot shows by itself.
- "Show the slots on the pages" is a view of one person, not a store setting.
- Open: the event `commerce:extend:before_switch_off` is the proposed name of the busy check; the page only shows its answers.
- Open: the server event names (`commerce:refund:before_send`, `commerce:tax:before_calculate`, ...) do not follow the `before_<verb>` and past tense rule; they need renaming before they are written once in `MishkaCommerce.Events`.

## Done when
- [ ] A test plugin switched on in one store shows its pieces there and not in another store.
- [ ] A plugin with work under way refuses to switch off and links to that work.
- [ ] Install, update and "Add a package" are refused for a store admin.
- [ ] The Hex and Git form refuses a bad name, address or version.
- [ ] Health numbers match the plugin page #59.
- [ ] A switched-off plugin leaves no piece on any page.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
