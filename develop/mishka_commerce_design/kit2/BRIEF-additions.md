# Brief: what the other shop platforms have and these boards lacked

Read `GUIDE.md` first (the contract of a page), then this file, then the pages named in your task. The big-screen admin of Mishka Commerce is drawn (44 boards, real connected sample data). A comparison with Shopify, WooCommerce, Wix, Webflow, BigCommerce, Medusa, Saleor, SmartStore and Craft Commerce found things a shop owner expects and these boards do not show yet. You add the ones of your lane to the existing boards.

## The bar (owner's words, 2026-12-02)

"We must be simpler than them and with more options and facilities." So:

- **One obvious way.** A feature is one button, one switch or one small card where the person already is. No new page for something that fits in a drawer. No second place to do the same thing.
- **Plain switches before settings pages.** A default that is right for most shops; the option is there when wanted.
- **More, not less.** What the others put in a paid app, show as part of Commerce or as a plugin slot. Nothing is cut to look simple.
- **Do not redesign.** A board keeps its layout, its wording and its numbers. You add to it. If an addition needs room, a card moves down; nothing else changes.

## Owner rules that hold for every addition

- **Plugins.** Totally plugin based: every new area gets a slot (`<slot0 n="commerce:<board>:<place>" what="..."/>`), and anything a plugin adds shows only when `D.plugOn(S, storeId, pluginId)` is true and carries `title="Added by the plugin <Name>..."`.
- **AI is Mishka Automation.** Commerce has no AI of its own. The shared button is already on the boards where it helps (`<auto/>`, `au: D.auto(H, {place})`, tasks in `data/auto.js`). Do not add another AI control. If your addition needs a task in that list, say so in your report.
- **Use the CMS.** Logs are "Activity of the CMS", notices go to "the notification centre of the CMS", emails are sent by the CMS mailer, people and roles are CMS users and roles, pages are CMS pages made in the page builder. Never invent another one.
- **mishka_gervaz.** The real admin is built with mishka_gervaz, so draw what it can build: a list is its table (columns, filters, tabs with counts, row actions, bulk actions; cards on a narrow screen); a form is `:standard`, `:tabs` or `:wizard`, on a page, in a drawer or as a sheet, with field types text, number, toggle, select with search, relation picker, choice cards, segmented, date, upload, key list (repeater), nested rows. A detail page, a dashboard and lanes are custom templates. Say nothing of this on the boards.
- **Master and store admin.** `H.sim.master` false is a store admin: what belongs to the owner of the install is locked with a line that says who can. In All stores (`H.sim.all`) every row names its store and every form that makes something asks for the store.
- **Import and export** stay on every board (`<io/>`, `D.io`). A new kind of record (credit notes, gift cards, record types) is part of the export columns.
- Wording: plain words for a shop owner; `D.many(n, 'word')` for counts; no em or en dash; no sentence about "the design"; no Iran or Persian context; money through `sim.f(n)` or `D.fm(n, cur)`, never a typed currency sign.

## New shared kit parts (written by the lead, use them, do not edit them)

- **Saved views** on a list: `vw: D.views(H, '<board>', { all: 'Every order', keys: {stateKey: default, ...}, cur: {stateKey: value now, ...}, also: {patch set with a view}, count: function (vals) { return rows that fit; }, ready: [['Name', {stateKey: value}, 'what it shows'], ...] })` and `<views/>` in the markup above the tabs. See `pages/Orders.page` and `data/views.js`. A view holds page-state keys only. Give two or three ready views that combine filters in a way the tabs do not.
- **Ask Mishka Automation**: `<auto/>` and `D.auto` (see above).
- **Reports** is a new board under Overview (`pages/Reports.page`): a link "See it as a report" goes there with `H.go({}, { report: '<id>' })`; ids: `day`, `prod`, `place`, `chan`, `wday`, `top`, `code`, `funnel`, `find`, `money`, `pay`, `tax`.

## Rules of the kit you must keep

- Every change a person makes writes the shared store with an Undo: `H.act({key: value}, 'What happened.', {tone})`. `H.put` merges one level; an Undo that must remove an entry is made by `H.act` itself. New shared-store keys are yours to name: prefix them with your lane letter and say them in your report (for example `aRisk`, `bWait`).
- Every control answers: a change on the page, a toast, a form, a drawer or another board. Every form field has limits (`len`, `min`, `max`, `req`, `check`) and the form names its save button.
- Page state keys: your own, never a chrome name (`ftab` and the others in `RESERVED`), never one the page already uses for something else.
- A page is long single lines of JS: never a `//` comment in the middle of a line (use `/* */`).
- The numbers of a board must still agree with the other boards (`facts`): do not change what an existing number counts. A new number that another board also shows must come from one shared function: ask the lead in your report instead of counting twice.
- `sim.store` is null in All stores (test `sim.all` first). Inside one store amounts are native.

## Working rules

- Work in `/Users/shahryar/Documents/Programming/Elixir/mishka_commerce/develop/mishka_commerce_design/kit2/` (`cd` there in every command; the cwd resets). `ls` is aliased: use `/bin/ls`, `/bin/cp -f`, `/bin/rm -f`. Lines are very long: print contexts with small python scripts, never `cat` a page. Edit with python scripts that assert the old text occurs once.
- You edit only the page files named in your task and, if you need data of your own, one new data file named in your task. Never another file: other writers work in the same folder at the same time and the lead owns the rest (`data.js`, the other `data/*.js`, `build.py`, `layout.py`, `runtime.js`, `shell.html`, `shapes.py`, every other page). If the kit lacks something, say so in your report and work with what exists.
- Keep every page valid at every save: a build reads all pages. If a build fails in a file that is not yours, wait a minute and build again.
- Build and check with your own tag and your own scratch folder (given in your task):

```
python3 build.py --tag <tag>
node test.mjs static <Boards> --tag <tag> 2>&1 | grep -v "^ok"
node test.mjs smoke <Boards> --tag <tag>
node check.mjs <Board> --tag <tag>            # one board at a time; must end with "all deep checks pass"; read the WARN lines
node test.mjs shot <Board> <scratch>/<name>.png --tag <tag> --store '{"site":"dar"}' --state '{"key":"value"}' --click "Button text" --wait 700
node world.mjs "<js expression over D, sim, S>"
```

  `--store` takes the design bar and any shared-store key: `{"site":"kiln"|"matcha"|"dar"|"all"}`, `{"mode":"cloud"}`, `{"role":"admin"}`, `{"slots":"on"}`. Look at your pictures (Read the png) for every addition, in kiln, dar, All stores and as a store admin, before you call it done. Run only these targeted commands with your board names: the machine is shared and short on memory, so never run a check without board names.
- Do not change `height=` by hand unless a board got taller: then raise it by what you added (the lead fits it at the end).

## Report

End with a short report: per board, what you added and where it sits; the shared-store keys you write; new slots; anything the kit lacked; anything you could not check.
