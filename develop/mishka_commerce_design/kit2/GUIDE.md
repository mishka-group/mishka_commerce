# Writing a board for this kit

Read this before you write or change a file in `pages/`. It is the contract that keeps boards written by different people connected and consistent. The README of the design folder says what the kit is; this file says how to work in it.

## The order of work for a step

1. **Data first, by one writer.** Everything the boards of a step show is added to one module in `data/` before any board is written: the sample records, the functions that read them with the shared store applied (`D.somethingNow(S, sid)`), and the functions that count (`D.somethingSum`). A board never counts a thing that another board also shows: it calls the shared function.
2. **Boards in parallel.** With the data in place, up to four writers each take two or three boards. Data that only one writer's boards show may go in that writer's own file in `data/`; anything another board shows comes from the shared module. The lead writes a brief for the step (see `BRIEF-steps-5-6.md`) that names the shared functions, the store keys and the facts keys. A writer edits only their own `pages/<Board>.page` files and builds with their own tag (`python3 build.py --tag <name>`). Nobody but the lead edits `data/`, `data.js`, `runtime.js`, `shell.html`, `build.py`, `layout.py` or another writer's page. Missing data or a missing kit part is asked from the lead, not worked around in a page.
3. **Links last, by the lead.** Links from older boards to the new ones, the Map, the canvas positions and the publish are done by one person after the boards are in.
4. **Checks before anything is called done** (see the end of this file).

## A page file

```
@@meta
title=<one line: what the board is>
height=<px; `python3 layout.py fit` sets it from the checks>
tab=<menu key>
@@head
[Commerce](Main) · [Parent](ParentBoard) · This board | H1 text | {{headSub}}
@@actions
<io/> or <io1/>, then buttons
@@main
markup
@@js
    var sim = H.sim; var S = H.S; var P = H.P;
    ...
    return {
      facts: { key: number },
      ...values for the markup
    };
```

Markup parts (expanded by `build.py`): `<ic n s w/>`, `<pill x/>`, `<stats x/>`, `<utabs x/>`, `<seg x/>`, `<search v set ph w/>`, `<kv x/>`, `<empty x/>`, `<togs x/>` (switch list from `D.togs`), `<storepick/>` (value `sp` from `D.setStore(H)`), `<slot0 n what/>`, `<plug n/>`, `<io/>`, `<io1/>`. Style words: `$card $soft $h2 $sub $lbl $pill $btn $btn2 $ibtn $in $mono $num $th $tr $tile $seg $dark $more $empty`. Use them instead of writing the same style again.

## Rules that are checked by a script

- **Undo takes back its own change, and only that.** Use `H.act(patch, 'What happened.', {tone})` for every change that offers Undo, or for a change made by several writes `var was = H.now(); ...the writes...; H.toast(text, {undo: H.back(was)})` with `H.back` called after the last write. Both keep the exact leaves the change wrote and put only those back, so an Undo pressed on an older message leaves newer changes alone. Do not write `undo:` by hand with `H.put` or `H.swap`: `put` leaves entries behind and `swap` of a whole key takes newer changes with it. (`D.cfgPut`, `D.togs` and `X.put` of `D.setStore` already do it right.)
- **Cancel changes nothing.** `H.ask({... then})` must not write before the person confirms.
- **A shared number is declared.** Every count that another board also shows goes into `facts: {key: n}` with the key the other boards use (`zones`, `rates`, `ways`, `provs`, `langs`, `lanePick`, `lanePack`, `lanePacked`, `laneWay`, `laneHold`, `cartsOpen`, `cartsWon`, `discGiven`, `discUses`). The check fails when two boards disagree. A new shared number gets a new key and a shared function in `data/`.
- **Every form field has limits.** Text and area: `len`. Number: `min`, `max` and, where a whole number is meant, `step: 1` (the default allows two decimals; money of a store without decimals needs `step: 1`). A value that must be there: `req`. An email or a code: `check`. Every form names its save button with `submit`.
- **It works in every store and mode.** kiln (USD), matcha (JPY, no decimals), dar (AED, Arabic), All stores (`sim.all`: `sim.store` is null), Cloud, store admin, plugin slots shown. Money is written with the store's own function (`D.fm(n, cur)`, or `X.m(n)` on a settings board), never with a typed sign. A place that shows other currencies on purpose carries `data-anycur="1"`.
- **All stores.** A list board shows every store with a store column. A settings board works on one store and starts with `<storepick/>`. Every form that makes something asks for the store.
- **Wording.** Plain words for a shop owner. `D.many(n, 'order')` for every count. No sentence about "this design" or a step number, no em or en dash, no double period, no empty brackets, no Iran or Persian context. An admin text never says what the kit is.
- **No control without an answer.** Every button, link and switch does something a person can see: a change on the page, a toast, a panel, a form or another board. A first or last "move" button says why it does nothing.
- **Nothing sticks out.** No text or button is cut off or wider than its card at 1440px, in any store. Long values get `white-space: nowrap; overflow: hidden; text-overflow: ellipsis` or a smaller grid.
- **No button or link inside a link.**

## Rules a person checks

- **Use what the CMS has.** The change log is the CMS Activity, team notices go to the CMS notification centre, people and roles are those of the CMS, public pages are CMS pages changed in the page builder, emails go through the CMS mailer, timed and conditional work is a workflow of Mishka Automation.
- **Open to plugins.** Wherever a shop could want other logic, draw a slot (`<slot0 n="commerce:<board>:<place>" what="..."/>`) and say in its text what a plugin adds there.
- **Import and export on every board** that lists or holds records (`<io/>` or `<io1/>` with `io: D.io(H, {...})`).
- **Connected.** A record named on a board is a link to its own board with the right selection (`H.go({key: id})`). A board that depends on another says so with a link, not with a sentence.
- **Real sample data.** Numbers come from the sample world (`H.sim`, the `data/` modules), so they add up across boards. Never type a total into a board.
- **Long lists** (more than about 20 items in a select or a chip list) are searchable and paged.

## Runtime, short

`H.set`, `H.val(k, d)`, `H.put(patch)`, `H.swap(patch)`, `H.act(patch, text, opts)`, `H.now()`, `H.sel(k, d)`, `H.go(sel, hint)`, `H.pick(stateKey, hintKey, def)`, `H.toast(text, {tone, undo, href, linkText, go})`, `H.say(text, {tone})`, `H.form(id, init)` with `H.forms.id = {title, sub, icon, w, submit, fields, done}`, `H.drawer({...})`, `H.ask({title, text, ok, tone, reason, then})`, `H.seg(key, items, def, onPick)`. State names the shell owns (never use them in a page): `form fv fv0 fe ftab fbusy dr cf cfText cfErr pop toasts frozen hq seenAt at atName ld`.

## Done means

```
python3 layout.py map && python3 build.py && python3 layout.py canvas
node test.mjs static            # every control has a handler, holes resolve, no dashes
node test.mjs smoke <Boards>    # every control does something
node check.mjs <Boards>         # every store and mode, wording, money, frames, forms, Cancel, Undo, shared numbers
python3 layout.py fit           # frames from the tallest real height, then build again
node hubtest.mjs                # the chain of links works
```

All of them pass with no FAIL, the WARN lines are read, and pictures of each new board were looked at in kiln, dar and All stores. Only then is a board linked, published and given to a click-through, which looks for new kinds of problems; each kind it finds becomes a rule in `check.mjs`.
