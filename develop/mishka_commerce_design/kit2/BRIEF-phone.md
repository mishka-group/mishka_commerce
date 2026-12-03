# Brief for the phone boards

Read `GUIDE.md` first (the contract of a page), then this file, then the two finished phone boards: `pages/MobSell.page` (the model for yours; it was written once with the small generator `phone_gen_example.py`, read that too, it shows the markup conventions in a readable form) and `pages/Mobile.page`. Then read the big-screen boards your phone screens stand for (named in your task): your screens show the same records and write the same shared-store keys.

## What is being designed

Mishka Commerce is a shop inside Mishka CMS: one install, many stores (sample stores `kiln` USD, `matcha` JPY, `dar` AED and Arabic), open source, also a service on Mishka Cloud, every area open to plugins. The admin is drawn on a canvas as boards with real, connected sample data. The big-screen admin is done (42 boards). Now the same admin on a phone: one phone app, drawn on six boards, four phones a board. Board 1 `Mobile` (the day) and board 2 `MobSell` (selling) are drawn. You draw one of the other four.

The bar: a shop owner with the phone in one hand finds the thing they do most on that page, one press away, with one wide button at the thumb. It must be simpler than Shopify, WooCommerce, Wix and the others on a phone, and still offer more: every menu page of the big admin has a phone screen, nothing says "open your computer" except a truly heavy editor (the page builder, the variant matrix, the flow editor), and even there the phone shows the state and the two or three most used actions. Be complete and creative: small charts, steps, a camera or a scan where a phone is the better tool. No filler, no lorem.

## Owner rules that hold for every screen

- **Plugins.** Totally plugin based: where a plugin adds something on the big screen it shows on the phone too, only when `D.plugOn(S, storeId, pluginId)` is true. Draw at least one plugin slot on your board: `<slot0 n="commerce:mobile:<place>" what="..."/>` inside a screen.
- **AI is Mishka Automation.** Commerce has no AI of its own. Any AI help (write a product text, suggest a price, draft a reply, pick a segment) is a button "Ask Mishka Automation" that starts a workflow or a task of the plugin Mishka Automation, shown only where `D.plugOn(S, storeId, 'automation')` is true, and it says where the result lands (a draft the person accepts, never a silent change). Where the plugin is off, nothing of it shows.
- **Use the CMS.** Logs are "Activity of the CMS", notices go to "the notification centre of the CMS", emails are sent by the CMS mailer, roles are CMS roles. Never invent another one.
- **mishka_gervaz.** The real admin is built with the library mishka_gervaz. What it gives on a phone, so design with it: a table shows as cards by itself on a narrow screen (so a list screen is the table of the big screen in its card shape); filters as chips or a drawer; row actions, bulk actions, load more; a form in `:standard`, `:tabs` or `:wizard` mode (a wizard is steps with Back and Next, each step validated, a step can save so the record is a draft); field types text, number, toggle, select with search, relation picker with search and paging, choice cards, segmented, date, upload dropzone, key list (repeater); a form can open as a drawer or sheet. It has no autosave, no built-in summary step (a review step is your own markup), no kanban, no charts, no detail page (those are custom templates). So: lists as cards, forms as full sheets or wizards inside the phone, and anything else is a custom template; say nothing of this on the screens, just design so it can be built.
- **Master and store admin.** `H.sim.master` false means a store admin: what belongs to the owner of the install is shown locked with a line that says who can. In All stores (`H.sim.all`) every card names its store and a form needs a store choice.
- Wording: plain words for a shop owner; `D.many(n, 'word')` for counts; no em or en dash; no sentence about "the design"; no Iran or Persian context; money through `D.fm(n, cur)` or `sim.f(n)`, never a typed currency sign.

## The shared phone kit (do not edit it)

Markup: your screens go inside `<phones>` ... `</phones>` in `@@main`. The build replaces these with the shared frame (`phone_head.html`, `phone_tail.html`): four phones from the list `phones` (each item is `ph`), the status bar, the header (back button or store tile, title, bell), a row of chips, then your screens, then the "More" sheet, the bottom bar and the caption under the phone. Under the phones put a two-column grid: a card "What changes on a phone here" (six rules of your board, as in MobSell) and `<phoneboards/>` (fed by `pboards: K.boards`).

JS: `var K = D.phoneKit(H, { here: '<YourFile>', def: [four screen ids] });` (in `data/phone.js`, read it):
- `K.scr(i)` the screen of phone i; `K.id(i)` the record it shows; `K.to(i, screen, id)` a press that changes the screen inside the phone.
- `K.jump(i, screen, id)` for a press that may lead to a screen of another phone board: returns `{isIn, isOut, href, go, tip, ext}`. In the markup draw two variants, as MobSell does: `<sc-if value="{{x.isIn}}"><button onClick="{{x.go}}">` and `<sc-if value="{{x.isOut}}"><a href="{{x.href}}" onClick="{{x.go}}" title="{{x.tip}}">`. Screen ids and their boards are in `D.PHONE_SCREENS`; use the ids given in your task. All six boards count as drawn.
- `K.frame(i, s)` every field the frame needs (start each phone with `Object.assign({}, EMPTY, K.frame(i, s))`); `K.back(i, screen, id, 'the returns')` the back button; `K.under(i, tab)` the chips that hang under a tab; `K.more(i)` the "More" sheet (your `else` branch); `K.cap(v, [title, note, big-screen board, link text, sel, hint])` the caption; `K.boards`; `K.needs`.
- Frame fields you set per screen: `title`, `hasSubs: true` with `chips: [{label, on, bg, fg, bd, pick}]` (and `subBtns`, `subLinks` from `K.under`), `hasBack`.
- Page state keys of the kit: `ms0..3` (screen), `mo0..3` (record), `mb0..3`. Your own state keys: two letters of your own plus the phone number, never `ms`, `mo`, `mb`, `mf`, `mk`, `ml`, `mh`, `mr`, `mc`, `mpk`, and never a chrome name such as `ftab`. Read a state value as `H.val('xx' + i, '') || default` so "Start again" (which sets them to '') works.

Conventions (see MobSell):
- A phone is 390 by 803 and does not scroll. A screen is `<sc-if value="{{ph.isX}}" hint-placeholder-val="{{false}}"><div style="flex: 1 1 auto; min-height: 0; overflow: hidden; display: flex; flex-direction: column; gap: 12px; padding: 12px 18px 0">...</div></sc-if>`. A list is clipped with the fade at its foot; show the first three to five cards. Check in pictures that nothing important is cut.
- One main action at the thumb: the action bar of MobSell (`hasAct`, `actT`, `actN`, `actIcon`, `act`, optional second button). Copy its markup into your page.
- A form is a full sheet inside the phone: its own screen with a back button, big fields, one question group at a time, Save at the thumb. Do not use `H.form` (that is the big-screen drawer). `H.ask` (a confirm with a reason) and `H.toast` with `undo` are fine.
- Every template value needs a default in `EMPTY`, also the ones of hidden screens.
- Every change writes the same shared-store key as the big-screen board (read that board's JS) and comes with an Undo, so the big screen and the phone always agree. Declare `facts: {...}` for the shared numbers you show, with the same keys as the big board.
- Text sizes: 15 to 16 px for names, 12.5 to 13.5 px for notes, numbers in 'Space Grotesk'. Touch targets at least 44 px.

## Working rules

- Work in `/Users/shahryar/Documents/Programming/Elixir/mishka_commerce/develop/mishka_commerce_design/kit2/` (`cd` there in every command; the cwd resets). `ls` is aliased: use `/bin/ls`, `/bin/cp -f`, `/bin/rm -f`. Lines are very long: print contexts with small python scripts, never `cat` a page.
- You create and edit only your own page file and, if you need data of your own, your own data file (both named in your task). Never edit another file: other writers work in the same folder at the same time, and the lead owns everything else (`data/phone.js`, `phone_head.html`, `phone_tail.html`, `build.py`, `layout.py`, `runtime.js`, every other page). If the kit lacks something, say so in your report and work with what exists.
- Write your page whole and save it valid: a build reads every page, so a half-written page breaks the build for everyone. Write it to your scratch folder first (a generator like `phone_gen_example.py` is a good way), then copy it into `pages/`. If a build fails in a file that is not yours, wait a minute and build again.
- A page is long single lines of JS: never write a `//` comment in the middle of a line (use `/* */`).
- `@@meta`: `title=On a phone, <name>: ...`, `height=1620` (the lead fits it), `tab=overview`. `@@head`: `[Commerce](Main) · [On a phone](Mobile) · <Name> | On a phone: <name> | {{headSub}}`. `@@actions`: as MobSell (`<io1/>` and "Start again").
- The canvas place, the Map and the links from other boards to yours are done by the lead.

## Build and check (your own tag and scratch folder, given in your task)

```
python3 build.py --tag <tag>
node test.mjs static <YourBoard> --tag <tag> 2>&1 | grep -v "^ok"
node test.mjs smoke <YourBoard> --tag <tag>
node check.mjs <YourBoard> --tag <tag>     # must end with "all deep checks pass"; read the WARN lines
node test.mjs shot <YourBoard> <scratch>/<name>.png --tag <tag> --store '{"site":"dar"}' --state '{"ms0":"<screen>"}' --wait 700
node world.mjs "<js expression over D, sim, S>"     # the data world in node; D.sim(20, {site: 'all'}) gives another view
```

`--store` takes the design bar and any shared-store key: `{"site":"kiln"|"matcha"|"dar"|"all"}`, `{"mode":"cloud"}`, `{"role":"admin"}`, `{"slots":"on"}`. `--state` sets page state, so every screen can be photographed (`ms0` .. `ms3`). Look at your pictures (Read the png) for every screen, and for the board in kiln, dar, All stores, Cloud and store admin, before you call it done. A link to a phone board that another writer has not saved yet is reported as dead by the static check: ignore only those. Run only these targeted commands with your board name: the machine is shared.

## Report

End with a short report: the screens you drew and what each does, the shared-store keys you write, anything the kit lacked, anything you could not check.
