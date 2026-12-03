"""Writes out/003-design.md: what every page shares. Built from the kit's own data (menu, how pages connect, gervaz shapes, plugin points)."""
import pathlib
import sys

KIT = pathlib.Path("/Users/shahryar/Documents/Programming/Elixir/mishka_commerce/develop/mishka_commerce_design/kit2")
sys.path.insert(0, str(KIT))
sys.argv = ["x"]
import layout as L  # noqa: E402
import shapes as SH  # noqa: E402
import ast
import pages as P  # noqa: E402

OUT = pathlib.Path(__file__).parent / "out"
_src = (KIT / "build.py").read_text()
_node = next(n for n in ast.parse(_src).body if isinstance(n, ast.Assign) and getattr(n.targets[0], "id", "") == "MENU")
MENU = ast.literal_eval(_node.value)
PG = P.PAGE_NO
NAME = {p[0]: p[1] for p in P.PAGES}


def ref(f):
    return f"{NAME.get(f, f)} (#{PG[f]})" if f in PG else NAME.get(f, f)


menu_rows = []
for key, label, f, count, hot, kids, step in MENU:
    under = ", ".join(ref(k[2]) + (" (master only)" if k[4] else "") for k in kids) or "none"
    menu_rows.append(f"| {label} (#{PG[f]}) | {under} | {'yes: ' + {'toShip': 'orders to ship', 'products': 'products'}.get(count, count) if count else 'no'} |")

conn = []
for entry, what, menu, opens in L.FAMILIES:
    for f, kids in menu:
        for k in kids:
            conn.append(f"| {ref(f)} | {k[1]} | {ref(k[0])} |")
    for o in opens:
        conn.append(f"| {ref(entry)} | {o[1]} | {ref(o[0])} |")
        for k in o[2]:
            conn.append(f"| {ref(o[0])} | {k[1]} | {ref(k[0])} |")

shape_rows = []
for p in P.PAGES:
    label, parts = SH.SHAPES.get(p[0], ("Custom page", []))
    shape_rows.append(f"| {ref(p[0])} | {label} | " + "; ".join(f"**{SH.KINDS[k][0]}**: {t}" for k, t in parts) + " |")

slots = L.read_slots()
slot_rows = "\n".join(f"| {ref(f)} | " + ", ".join(f"`{e}`" for e in evs) + " |" for f, evs in slots)
nslots = len({e for _, evs in slots for e in evs})

body = f"""Part of #{P.PLAN}. Every page issue points here for what the pages share.

## The rules of the design

1. **One obvious way.** A thing is done in one place, with one button, where the person already is. Simpler than the shop platforms people know, with more options: plain switches before settings pages.
2. **Every page is connected and real.** A number opens the list it counts; a row opens its record; the same number is the same on every page that shows it.
3. **A store is one site.** A master sees All stores (every list gains a store column, money is shown in one currency at today's rate) and changes one store; a store admin has one store and no store switch. Every form works for both.
4. **The CMS does what it already does.** Logs are Activity, notices are the notification centre, emails are the mailer, people and permissions are the CMS's, the Overview is made of dashboard widgets, shop pages are CMS pages in the page builder.
5. **Everything is a plugin point.** Each page says where a plugin adds a column, a filter, an action, a card or a step. A plugin that is off leaves no part on any page.
6. **Help from a model comes only from Mishka Automation**, as one button "Ask Automation" that starts a workflow and brings back a draft a person accepts. Where Automation is not on, the button is not there.
7. **Import and export on every page**, in the shapes of the API.
8. **Live.** Lists and numbers move by themselves over PubSub; one "Live / Paused" switch in the top bar holds every page still.

## The menu

One entry "Commerce" in the admin menu, two levels under it, from the `sidebar:menus` plugin. A page that is not a menu link lights the entry it belongs to.

| Entry | Under it | Count shown |
|---|---|---|
{chr(10).join(menu_rows)}

## How pages connect

| From | Press | Opens |
|---|---|---|
{chr(10).join(conn)}

A page opened with a choice (a filter, a tab, a record) takes it from the link, so the press goes on where it left.

## The top bar

- **Search** (`topbar:search`): orders by number, products, customers; on a Commerce page the placeholder names them.
- **Live / Paused**: shared by all pages.
- **Store switch** of the CMS for a master (`MishkaCmsCore.Accounts.AdminSite`): one store or All stores.
- **The bell** (`topbar:needs`): what needs a person (orders to ship, low stock, returns, a failed payout, a plugin update), the same list as "Needs you" on the Overview.

## How each page is built with mishka_gervaz

Table = the gervaz table as it is (columns, filters, tabs with counts, row and bulk actions, live rows; cards on a narrow screen). Form = a gervaz form in standard, tabs or wizard mode, on a page, in a drawer or as a sheet. Custom template = a template or LiveView of Commerce made of gervaz parts. Into gervaz = not in gervaz yet, asked in #{P.NEED['gervaz']}.

| Page | Shape | Parts |
|---|---|---|
{chr(10).join(shape_rows)}

## Shared patterns

- **A form** opens as a drawer over the page; a long one is a wizard or has tabs. Required fields are marked, every field has its limit and its plain error, the save button is named by what it does. Leaving a changed form asks first. In All stores a form that makes something starts with the store.
- **A confirm** for what cannot be taken back asks for a reason where the reason matters (refund, block, erase, pause a store).
- **A toast** after every change, with Undo where the change can be taken back; a long run says it is in Activity and that the notification centre will tell.
- **States**: loading as a skeleton, empty with the one action that fills it, "nothing found" with a way to clear the filters, an error as a short sentence a person can act on.
- **Status pills** use one set of words per record kind on every page.
- **Saved views** above the tabs of a list: a few ready ones, and "Save this view" for the filters set now, for oneself or for every admin of the store.
- **Import / Export** in the action bar of every page: one form (rows, format, columns, keep the ids; import with a dry run). Products and Stores also bring a whole shop over from another platform through the same form (a source, a dry run, then a run in the background that Activity follows).
- **Ask Automation** in the action bar where a model can help (Overview, Reports, product, order, return, customer, segments, discount, emails, carts, stock).
- **Money** is written with the store's currency; in All stores in one currency at today's rate, and said so.
- **Right to left**: a store in a right-to-left language shows its own texts right to left; the admin layout stays as the CMS has it.

## Live updates

| Topic | Sent when | Pages that listen |
|---|---|---|
| `commerce:<store>:orders` | an order is placed, paid, moved a step, changed, refunded | Overview, Live view, Orders, One order, Fulfilment, the bell |
| `commerce:<store>:products` | a product is published, hidden, changed in price or type; a collection changes | Products, One product, Collections, One collection, Storefront |
| `commerce:<store>:stock` | stock moves, a batch is received, a variant runs low or sells out | Stock, Products, One product, Overview, Live view |
| `commerce:<store>:carts` | a cart is started, left, reminded, won back | Abandoned carts, One cart, Live view |
| `commerce:<store>:returns` | a return is asked for, decided, received, refunded | Returns, One return, One order, the bell |
| `commerce:<store>:payments` | a payment succeeds or fails, a payout moves, a provider's health changes | Payments, One provider, Payouts, Live view |
| `commerce:<store>:plugins` | a plugin is switched, updated, or fails | Extend, One plugin, every page that shows its part |
| `commerce:<store>:customers` | a customer is made, changed, merged, erased; store credit moves | Customers, One customer, Segments |
| `commerce:<store>:store` | a store is made ready, paused, opened, closed; a plan limit is near | Stores, One store, Plan and usage |
| `commerce:<store>:deliveries` | a webhook delivery is sent, fails, is sent again | Developers |

## Plugin points drawn on the pages

{nslots} points, each an event of mishka_installer a plugin answers to add its piece. The pictures of a page show them outlined.

Names follow one rule: `commerce:<page>:<place>` is a place on a page a plugin fills (below); `commerce:<record>:before_<verb>` runs before Commerce does something and its answer is read (a plugin may change it or stop it with a reason); a past tense (`commerce:order:placed`) tells what happened and nothing is read back. Every name is written once in `MishkaCommerce.Events`.

| Page | Points |
|---|---|
{slot_rows}

## The phone

The same admin on a narrow screen, not another app: a bottom bar (Overview, Orders, Products, Customers, More), a two-level "More" sheet from the same menu, tables as cards, filters as chips, forms as sheets, one wide action at the thumb. The six phone pages: {", ".join(ref(f) for f in ["Mobile", "MobSell", "MobCat", "MobBuy", "MobSet", "MobExt"])}.

## Done when
- [ ] The menu, the top bar parts, the saved views, the import and export form and the "Ask Automation" button exist once and every page uses them.
- [ ] A browser test walks every row of "How pages connect".
- [ ] A switched-off plugin leaves no part on any page.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
"""
(OUT / "003-design.md").write_text("Design: the menu, how pages connect, live updates, shared patterns, the phone\n---\n" + body)
print("003-design.md", len(body.splitlines()), "lines;", nslots, "plugin points")
