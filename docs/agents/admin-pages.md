# Admin pages: how they are built, and what goes to the core

Every Commerce admin page follows one shape, the one the Mishka extensions share. Read this before
building a page. The page's own issue (#23 to #69) says what is on it, and #3 says what all pages share
and which gervaz shape each one has. `Products`, `Product`, `ProductEdit`, `Customers`, `Customer`, `Stock`, `Settings` and `Languages` are built: copy
the nearest. The pieces they are made of: [tables-and-forms.md](tables-and-forms.md).

Read first, in the `__extensions/` folder of the CMS checkout:

- a plain list page: `mishka_document/lib/mishka_document_web/live/admin/dashboard/tag/` with its
  resource, and `mishka_blog/lib/mishka_blog/resources/tag.ex`;
- a list with a custom look: `mishka_blog/lib/mishka_blog_web/templates/post_card.ex` and
  `mishka_document/lib/mishka_document_web/templates/issue_card.ex`;
- a page of numbers: `mishka_blog/lib/mishka_blog_web/live/admin/dashboard/analytics/` and the widgets
  in `mishka_blog/lib/mishka_blog/dashboard/widgets/`.

## The shape

- **The resource declares the table** in its `mishka_gervaz do table … end` block: `identity`,
  `source` (`read {:master_read, :read}`, `preload master: [:site]`), `columns`, `filters`,
  `bulk_actions`, `realtime`, `pagination`, `url_sync`, `empty_state`, `error_state`, and
  `presentation do template …; ui_adapter MishkaCommerceWeb.UIAdapter end`.
- **A look the stock template cannot draw is a custom gervaz table template**
  (`MishkaGervaz.Table.Behaviours.Template`: `render/1`, `render_item/1`, `render_empty/1`,
  `render_loading/1`, ending with `Templates.Shared.render_overlays/1`). A second view is a second
  template in `switchable_templates` (Products as a table or a gallery, #29).
- **Commerce has these templates; a list picks one** and gives it `template_options` (each module's doc
  says which). The pieces page (`dev/`, `/admin/dashboard/commerce-pieces/tables` in the test router)
  has each with sample rows:

  | Template (`MishkaCommerceWeb.Templates`) | For |
  |---|---|
  | `Rows` | Orders, Products, Stock, Returns, Customers, Segments, Discounts, Abandoned carts, Payouts, Custom fields, Rules, Developers, Stores, every report |
  | `MiniRows` | the small tables in the cards of a "One ..." page |
  | `Gallery` with a card of `Cards` | Products, Collections, Payments, Extend, Shipping, Stores |
  | `Lanes` | Fulfilment |
  | `GroupedList` | Emails, built-in rules, the switches of Settings |
  | `Stream` | Live view (`look: :feed`), "What happened", the stock log |
  | `EditGrid` | Products' grid, the numbers of Stock, count mode, variant prices |
  | `StepCards` | Order flow (`look: :flow`), the order of ways to pay, a hand-made collection, the menu |
  | `Tracking` | One shipment, One return |

- **A table that switches looks draws a row and a card with the same tag** (`<div>`): LiveView empties a stream row whose
  id comes back with another one.
- **A page with an `EditGrid` attaches `Templates.EditGrid.Leaving`** after `Ask`, and draws its `guard/1` and `window/1`, so
  leaving asks while something is typed. What a cell must be goes in the grid's `check:` option.
- **LiveView does not patch the value of the box the cursor is in, nor right after it left.** The server cannot say what such a box
  shows. So a grid never changes a box by itself: the cell says "Now it is 13.00." with "Show it", and a save compares with what
  the box showed. A box that must say something else gets a new `id`.
- **A filter no control shows is `visible` for everybody and named in `quiet:`**, with `Components.mark_bar/1` over the list:
  gervaz drops a filter that is not visible from the address.
- **Every table names the gate**: `events do hooks MishkaCommerceWeb.Templates.Gate.Hooks end`. A template
  hides what gervaz's stock one hides, and the hooks refuse the same action when its event is sent by hand.
  A test fails on a table without it. A table with hooks of its own writes them in its `hooks` section, as
  always. The resource's policies stay the first lock.
- **Row buttons need their room**: the column of the buttons is 130px, enough for one with a word. A table with
  more says so in `row_actions do actions_layout do width "216px" end`, or keeps the one people press most and puts the
  rest in a `dropdown` (`pay/__fragments/tax_places.ex`). Look at it in the right-to-left store too.
- **The list's head**: `SavedViews.row/1` in the table's `before_table` slot, `IoButton`, `AskButton`, and
  `LiveSwitch.tables/3` in `mount`.
- **The page is thin**: `use MishkaCmsCore.ExtensionLiveView`, the core's site pick on mount
  (`on_mount MishkaCmsCore.Accounts.AdminSite`), URL state through
  `MishkaGervaz.Table.Web.UrlSync.decode/3` into `@url_state`, the table as
  `<.live_component module={MishkaGervaz.Table.Web.Live} …>`, toasts through `MishkaGervaz.Toast`.
- **Stores:** a master picks the store in the core's top bar switcher
  (`MishkaCmsCore.Accounts.AdminSite`). On one store the page acts as that store's admin; on All stores
  it shows every store's rows with a store column, money in one currency at today's rate, and a form
  that makes something starts with the store.
- **Live:** the table's `realtime` follows its resource (`<prefix>:created | :updated | :destroyed`,
  the blog's convention). The topics a Commerce page listens to are in the "Live updates" table of #3
  (`commerce:<store>:orders`, ...); a page never spells a topic by itself.
- **Bulk and row actions:** gervaz `bulk_actions` call the resource's update actions; a confirm comes
  first where the page's issue asks. A final action has no Undo (AGENTS.md, rule 28).
- **Import / Export** and saved views are on every list (#3, #18). What gervaz lacks for them is asked
  in #19; until it lands, a component here does the job, written so it can be dropped.

## Places a plugin fills

The plan gives every place on a page a name, `commerce:<page>:<place>` (the list is on #3), and all
names are written once in `MishkaCommerce.Events`. The core has a ready mechanism for parts of a page:
`MishkaCmsCoreWeb.Live.Admin.PageParts`, on the event `"dashboard:page_parts"`:

```elixir
tabs = PageParts.all("my_extension.record", :tab, %{actor: user, site_id: site_id, record: record})
```

- A part is `PageParts.Part`: `key` (an extension's starts with its name and a dot), `label`
  (`gettext_noop`), `order`, `permissions` (any one is enough), `component` or `render`, `count`,
  `shown?`, `handle`, `area`, `icon`, `tone`.
- A malformed part is dropped and logged; a part the person lacks the permissions of is not drawn.
- A plugin proves itself with `use MishkaCmsCore.Test.PagePartsCase, plugin: …, page: …, kind: …`.

The plan's names sit on `PageParts` through `MishkaCommerce.Events.place/1` (ADR 0001): a plugin draws at
`commerce:order:side` with `use MishkaCommerce.Slot, place: MishkaCommerce.Events.order_side()`.

### Settings: a card, a tile, a switch

| An area wants | It writes |
|---|---|
| a card | `use MishkaCommerce.Slot, place: Events.settings_sections(), area: "main"` (or `"side"`), with a live component |
| a tile of "Set up elsewhere" | the same with `area: "setup"` and a component that draws `MishkaCommerceWeb.Parts.Store.SetupTile.tile/1` |
| a switch or a number of "Rules of the store" | `Settings.define(key, :boolean, group: "orders", ...)` in its `settings/0`, and the code that reads it |
| a bar on Languages, and its rows in "Texts that are missing" | `use MishkaCommerce.Plugin.Texts` (`Catalogue.Hooks.ProductTexts` and `CollectionTexts` are two) |

Each hook is one line in the area's `plugins/0`. A card is given `context`
(`site_id`, `site_name`, `actor`), and hears the store's news as `update(%{heard: message}, socket)`: the moduledoc of
the page has the whole of it. A setting that is a list tells in "Last changes" what was added and what was
taken off; a resource that joins `MishkaCommerce.EventLog` gets its sentences and its area in
`Store.Helpers.ChangeWords`, and a plugin's defines `MishkaCommerce.Store.Told` (`Test.Assertions.assert_in_words/1` fails one
without). A refused button says why with `Shared.Refusal.sentence/1`.

## A search picker takes what was typed

A form with a field in `mode :search` names the three handlers of `MishkaCommerceWeb.FormTemplates.TypedPick` in its
`events`: a text that is exactly one of the choices is taken, and any other is refused on the field, so a save never
says it kept what it dropped. A form with a switch between ways names `Chosen.Submit` as its `submit`, which settles the
pickers too. `typed_pick_test.exs` holds every form to it.

## The keyboard stays where the person is

- A row's button that opens a form of the page is `type Actions.Opens`: the window opens in the browser, from the
  button, and closing gives the keyboard back to it. `FormWindow.show/3` opens from the server, for a bulk action,
  and has no button to go back to.
- A change to rows a table shows is `Table.touch(id, ids)`. `gervaz_refresh: true` draws all rows anew and takes the
  keyboard away; keep it for a new row or another order.
- A card's root takes the `id` its template gives it, and a button of a row has one, or a row drawn again is another
  element to the browser.
- A card that leaves with the button that was pressed hands the keyboard on: the Stock page's `focus_on/2` after a batch.

## A choice drawn again

`segmented/1` and any `for` of HEEx reads the assign inside its body, never in a second generator
(`for option <- @options, on? <- [option == @value]`): that one is drawn again only when `@options` changes.

## A record page

One order, One product, One customer and the other "One ..." pages are drawn on
`MishkaCmsCoreWeb.Live.Admin.RecordPage`: `frame/1` (trail, title, pills, buttons, the "More actions"
menu, the tabs) and `not_here/1` for a record the person may not read or that is gone. A record that
moves is read once for the page, its blocks are worked out from that read, and a live burst is read once
(`LivePage.soon/2`). A page adds no route or menu entry of its own outside `Routes` and `SidebarMenu`.

## A list and its one-record page

`Products` and `Product` are the pair to copy:

| Need | Where it is |
|---|---|
| Tabs, tiles, ready views and the foot from one count | `Catalogue.counts/1`, given by the `:state` filter's counts and read by `Parts.Catalogue.ProductTiles` |
| What a line says, in a fixed number of queries | one batched `:listed` calculation (`Catalogue.Calculations.Listed`) |
| One set of filters for two tables | a fragment (`ProductFilters`) with the same `url_sync` prefix in both |
| A page key in the address beside the table's | `preserve_params [:grid]` in `url_sync` |
| Changes to many rows with an Undo, each in its own store | `Parts.Catalogue.Moves` |
| A page that is no menu entry | an item with `nav: false` and `mark:` in the area's `menu/0`; without it the core refuses the page |
| Buttons of plugins in a head | `Slots.actions/1`, answered by `"commerce_part"` with `Slots.handle/4` |
| A button to a page of a later lane | `Shared.Pages.path/2`, `nil` until its route is there |
| The number in the menu | a notifier and an `@reboot` action (`Catalogue.Notifiers.CountProducts`); a plain tone is no badge on a phone |
| A menu at the end of a row | `actions_layout do dropdown [:more] end` |

## A day and a time

A moment is kept in UTC and told on the clock of its store: `TimeZones.at(moment, site_id)` before `Localized.date/1`, and "today" is
`TimeZones.today(site_id)`. A table loads `calculate :store_time, :term, {StoreTime, of: :inserted_at}`, one read for each store.
A `Date` is written as it is, and "3 minutes ago" needs neither.

## A resource with many pages

When the pages of a resource make its file long, a page's additions (attributes, actions,
calculations, its gervaz table) go into its own Spark fragment in `resources/__fragments/`, one line
each in `fragments: [...]`.

## Generic pieces in mishka_cms_core (hard rule 3)

These are what every extension's admin page needs. Use them; when a generic piece is missing, add it to
the core, not here:

| Piece | In the core |
|---|---|
| Site pick on mount, Site cell | `MishkaCmsCore.Accounts.AdminSite`, `MishkaCmsCoreWeb.Templates.SiteCell` |
| Live page, pause live, countdown, copy | `MishkaCmsCoreWeb.Live.Admin.LivePage` |
| Parts another extension adds | `MishkaCmsCoreWeb.Live.Admin.PageParts`, `MishkaCmsCore.Test.PagePartsCase` |
| Record page frame, tabs in the address, not here | `MishkaCmsCoreWeb.Live.Admin.RecordPage` |
| A block that reads by itself, with "Try again" | `MishkaCmsCoreWeb.Live.Admin.Panel` |
| Window, drawer, discard guard | `MishkaCmsCoreWeb.Live.Admin.Windows` (`drawer/1`, `open(socket, id, :drawer)`) |
| Confirm, a reason, a word to type | `MishkaCmsCoreWeb.Live.Admin.Ask` (`reason:`, `answer:`) |
| Address names, picked rows | `UrlNames`, `Picked` (same folder) |
| Sidebar count | `MishkaCmsCore.Sidebar.Counts` |
| A file handed to the browser | `MishkaCmsCoreWeb.DownloadController` |
| Overview cards | `MishkaCmsCore.Dashboard.Widget` |

Checked 2026-12-21 against the core's admin helpers.

### Customers and One customer: what a lane adds

| A lane wants | It writes |
|---|---|
| a tile over the list, or over one customer | `use MishkaCommerce.Slot, place: Events.customers_tiles()` or `Events.customer_tiles()` |
| the groups over the list | the same at `Events.customers_groups()` |
| a card in the wide column, or in the narrow one | `Events.customer_main()`, `Events.customer_side()` |
| a button of the head | `Events.customer_actions()` |
| a line of what happened that is the plugin's own | `Events.customer_timeline()` |
| its own rows moved by a merge | a listener on `MishkaCommerce.Buyers.Signals` and a line in `Buyers.Merge.moves/2` |

A place with no part draws nothing. A part gets `record` (the customer) and `user`.
