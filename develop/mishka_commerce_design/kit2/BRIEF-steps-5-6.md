# Brief for the boards of steps 5 and 6

Read `GUIDE.md` first (the contract), then this file, then two or three finished boards as examples of the level expected: `pages/Shipping.page` (a settings board of one store: store picker, forms, switches), `pages/Providers.page` with `pages/Provider.page` (a list and the board of one record, joined by a selection), `pages/Customers.page` (a list board that also works in All stores), `pages/Settings.page` (master and store admin).

## What is being designed

Mishka Commerce is a shop that lives inside Mishka CMS: one install, many stores, each store with its own payments, languages and settings. It is open source, it also runs as a service on Mishka Cloud, and every area is open to plugins of `mishka_installer`. The first buyer is an agency that runs many client sites. These boards are the admin. They are static mock-ups with real, connected sample data: three stores (`kiln` Kiln & Co., USD, English and Spanish; `matcha` Matcha-dō, JPY with no decimals, on the Free plan; `dar` Dar Al-Bunn, AED, Arabic), a master who can see All stores, a store admin who sees one, and two modes (self-hosted, Mishka Cloud).

Step 5 is "Extend": Modules, One module, Order flow, Rules, Custom fields, Developers, Segments. Step 6 is the install: Stores, One store, Plan and usage, On a phone.

The bar for every board: a shop owner who has used Shopify or WooCommerce opens it and finds everything they expect and a few things they did not; an agency owner sees at once that it works for many stores; a developer sees where their code plugs in. Be complete and creative: charts and small pictures where they explain, empty states, what happens at a limit, a clear next action. No filler.

## Working rules (short; GUIDE.md has the rest)

- Work in `/Users/shahryar/Documents/Programming/Elixir/mishka_commerce/develop/mishka_commerce_design/kit2/` (`cd` there in every command; the cwd resets). `ls` is aliased: use `/bin/ls`, `/bin/cp -f`, `/bin/rm -f`. Lines are long: print contexts with small python scripts, not with `grep -o`.
- You edit only your own page files and your own data file (named in your task). Never edit another file. Other writers and fixers are working at the same time in the same folder; the lead owns `data/extend.js`, `data/stores.js`, `data.js`, `runtime.js`, `shell.html`, `build.py`, `layout.py`, `check.mjs`. If you need something there, say so in your report and work with what exists.
- Write a page whole and save it valid: a build reads every page, so a half-written page breaks the build for everyone. If a build fails in a file that is not yours, wait a minute and build again.
- Data that only your boards show goes into your own data file as `D.NAME = ...` and functions (the build adds a data file to a page when the page uses a name it defines). Anything another board shows is read from the shared functions below; never count it again.
- The menu, the Map, the canvas place and the links from older boards to yours are done by the lead after you.
- `@@meta` needs `title=`, `height=` (a guess; the lead fits it), `tab=` (given in your task).
- Every board: `<io/>` or `<io1/>` where it lists or holds records, at least one plugin slot (`<slot0 n="commerce:<board>:<place>" what="..."/>`), links to every board it names, `facts: {...}` for shared numbers, and it must work for kiln, matcha, dar, All stores, Cloud, store admin, and with the slots shown.
- Master and store admin: what belongs to the owner of the install (installing or removing a plugin, the plan, stores) is shown to a store admin but locked, with a line that says who can (`H.sim.master` is false for a store admin).
- Wording: plain words for a shop owner, `D.many(n, 'word')` for counts, no em or en dash, no sentence about "the design", no Iran or Persian context, money through `D.fm(n, cur)` or `X.m(n)`, never a typed currency sign. Sample prices and limits of plans come from the data, never typed.

## Build and check (use your own tag and scratch folder, given in your task)

```
python3 build.py --tag <tag>
node test.mjs static --tag <tag> 2>&1 | grep -v "^ok"
node test.mjs smoke <YourBoards> --tag <tag>
node check.mjs <YourBoards> --tag <tag>          # must end with "all deep checks pass"; read the WARN lines
node test.mjs shot <Board> <scratch>/<name>.png --tag <tag> --store '{"site":"dar"}' --wait 600
node world.mjs "<js expression over D, sim, S>"   # the data world; D.sim(20, {site: 'all'}) gives another view
```

`--store` takes the design bar state: `{"site":"kiln"|"matcha"|"dar"|"all"}`, `{"mode":"cloud"}`, `{"role":"admin"}`, `{"slots":"on"}`, and any shared-store key (for a selection: `{"sel":{"plug":"labels"}}`). Look at your pictures (Read the png) in kiln, dar, All stores, Cloud and store admin before you call a board done. Run only these targeted commands with your board names: the machine is shared.

## Shared data for step 5 (`data/extend.js`, read it)

- Plugins: `D.PLUGS` (16: 7 installed, 9 in the library; fields id, name, by, kind official/community/enterprise, ver, next, needed, lib, price, icon, tile, ink, on, what, slots, events, adds [[kind, text, board file]], may, news). `D.plugsNow(S)` adds `here`, `stores`, `ver`, `upd`, `kindText`, `kindTone`. `D.plugOn(S, sid, id)`. `D.plugSum(S, sid)` gives `{installed, on, off, updates, library, slotsUsed, names}` (`sid` null: the whole install). `D.plug(id)`.
  Shared-store keys: `plug {'store:id': true|false}` (on in a store), `plugAdd [ids]` (installed from the library), `plugGone [ids]` (removed), `plugVer {id: version}` (updated).
  The plugins the older boards already show: Warehouse (Kiln only: the step "Picked", the lane "To pick"), Parcel labels (couriers), Product reviews (all three stores), Gift notes (not in Matcha-dō), Mishka Pay (needed), Mishka Automation, Mishka Migration.
- Slots: `D.slotsNow(S, sid)` gives every slot the boards draw `{n, f (board file), what, by [plugins that fill it]}`; the list is made by the build from the pages, so it grows by itself.
- Server events of mishka_installer: `D.EVENTS_IN`, `D.eventsNow(S, sid)` gives `{n, when, may, by}`. Events told to the outside (webhooks, the "when" of a rule): `D.EVENTS_OUT` `[name, what happened, record]`.
- Order flow: `D.flowNow(S, sid, orders)` gives the steps of a store `{id, no, k (name), k0, renamed, icon, by, plug, core, own, who, hrs (target), n (orders waiting after this step), lane, auto [{t, i, on}], autoOn, when}`; pass the orders of that store (`H.sim.orders.filter(o => o.store === sid)`; in a store view `H.sim.orders`). `D.flowSum(S, sid)`. `D.FLOW_TEAMS`.
  Shared-store keys: `flowName {'store:step': name}`, `flowAdd {store: [{id, k, after, who, hrs}]}`, `flowWho`, `flowHrs` `{'store:step': value}`, `flowOff {'store:step:i': true}`.
  `lane` names the lane of Fulfilment a step reads (`pick`, `pack`, `packed`, `way`, `done`). A board that shows these counts for one store (not in All stores) declares the facts `lanePick`, `lanePack`, `lanePacked`, `laneWay` for the lanes it shows.
- Rules: `D.builtRules(S, sid)` gives the switches that live on other boards `{group, id, t, file, on, cfg, key}`: a rule with `cfg` is a setting of the store (write with `X.put({[cfg]: value}, text)` of `D.setStore(H)`); a rule with `key` lives in a shared map for all stores (write with `H.act({[key]: {[id]: value}}, text)`). `D.rulesNow(S, sid)` gives the custom rules `{id, name, when, ifs [[what, how, value]], then [text], on, ran, last (minutes), made}`; keys `rule {'store:id': {on, name, gone}}`, `newRules {store: [[id, name, when, ifs, then, on, 0, 0, true]]}`. `D.ruleSum(S, sid)`.
- Segments: `D.segsNow(sim, S)` gives `{id, name, note, conds, store ('*' or a store id), uses [[board, text]], rows (buyers, the rows of D.custRows), n, share, mail, made}`; `D.segText(cond, cur)`, `D.segMatch(row, conds)`, `D.SEG_FIELDS`, `D.SEG_HOW`, `D.SEG_GROUPS`; keys `seg {id: {name, gone}}`, `newSegs [[id, name, note, conds, store, [], true]]`. `D.segSum(sim, S)`.
- New facts keys: `plugs` (installed), `plugsOn` (on in the store shown), `plugUpd` (updates waiting), `flowSteps`, `rulesOn`, `segs`, `stores`. Use the same key only for the same number.

## Shared data for step 6 (`data/stores.js`, read it)

`D.storesNow(sim, S)` (every store with state, plan, numbers, `steps` of the setup, `use` meters, `team`, `plugs`; a store made with the wizard has `made: true`, `state: 'setup'` and no numbers), `D.storeSum(sim, S)`, `D.setupSteps(S, sid, v)`, `D.useNow(S, sid, v)` (`v` is `sim.per[sid]`), `D.PLAN_CAP`, `D.PLAN_HAS`, `D.PLANS` (in data.js: free and hosted, price in USD a month, fee %), `D.billNow(stores)`, `D.billsPast(bill)`, `D.TEAM`, `D.teamN(sid)`, `D.VERSIONS`, `D.STORE_CURS`, `D.STORE_LANGS`, `D.USE`. Key `newStores [{id, name, host, cur, lang, plan, what, from}]`. A store is paused with the setting `paused` (`D.cfgPut(H, sid, {paused: true}, text)`), the same one Settings uses.

From the older steps: `D.setStore(H)` (the store a settings board works on; `<storepick/>`), `D.cfg` / `D.cfgPut`, `D.setupSum(S, sid)` (zones, rates, ways, provs, langs), `D.langsNow(S, sid)`, `D.custRows(sim, S)`, `D.lanes(orders)`, `H.sim` (`all`, `site`, `store`, `cloud`, `master`, `ids`, `per[sid]`, `orders`, `cur`, `f(n)` money of the view), `D.store(sid)`, `D.STORES`.
