  // Step 6, the boards "Plan and usage" and "On a phone": what only these two show.
  // What happens when a meter of a Mishka Cloud plan reaches its limit. The key is the id of a meter of D.useNow.
  D.USE_AT = { products: 'a new product cannot be added. What is on sale stays on sale.', staff: 'nobody new can be invited. The people who are in keep their access.', storage: 'new photos and files are refused. What is stored stays.',
    emails: 'order emails still go out. Marketing emails wait for the next month.', api: 'calls are slowed down for the rest of the day, never the checkout.' };
  D.USE_ICON = { products: 'box', staff: 'users', storage: 'photo', emails: 'mail', api: 'code' };
  D.USE_CAP = { products: 'products', staff: 'staff', storage: 'storageGb', emails: 'emails', api: 'api' }; // meter id to the key of D.PLAN_CAP
  // The card the bill of Mishka Cloud is charged to. It belongs to the owner of the install and is changed in the billing of Mishka Cloud.
  D.CLOUD_CARD = { brand: 'Visa', last: '4242', exp: '08/28', mail: 'billing@example.com', day: 'January 1', month: 'December 2026' };
  D.MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  // The day a bill of a month was charged: the first day of the month after it.
  D.billDay = function (month) { var i = D.MONTHS.indexOf(String(month).split(' ')[0]); return D.MONTHS[(i + 1) % 12] + ' 1'; };
  // Where help comes from on a self-hosted install: icon, title, note, what the button says, what happens.
  D.HELP = [['chat', 'The community', 'Questions and answers on the forum, free, read by the people who write Mishka.', 'Open the forum', 'The community forum opens in a new tab.'],
    ['git', 'Issues and code', 'A bug or an idea goes to the public repository. Everyone can read the code and send a change.', 'Open the repository', 'The repository of Mishka Commerce opens in a new tab.'],
    ['book', 'The docs', 'Guides for a shop owner and for a developer, one version for each release.', 'Open the docs', 'The docs of this version open in a new tab.'],
    ['shield', 'Paid support', 'A person of the Mishka team answers by email within a working day, under a contract for your install.', 'Ask for an offer', 'The request for paid support opens. Nothing is ordered yet.']];
  // What goes with a store when it moves from a self-hosted install to Mishka Cloud: icon, what, how.
  D.MOVE_STEPS = [['download', 'Export here', 'One file with everything of the store, made while the shop stays open.'], ['cloud', 'Check on Mishka Cloud', 'The store is built from the file. You look at it on a test address first.'], ['globe', 'Point the domain', 'The address moves when you say so. Buyers keep their sign-in and their order history.']];

  // On a phone. The bottom bar is the first level of the menu, "More" holds the rest with the second level under each entry.
  D.PHONE_TABS = [['overview', 'Overview', 'home', 'Main'], ['orders', 'Orders', 'receipt', 'Orders'], ['products', 'Products', 'box', 'Products'], ['customers', 'Customers', 'users', 'Customers'], ['more', 'More', 'menu', '']];
  // The shelf of a variant in the warehouse, the same one the pick list of Fulfilment prints.
  D.shelf = function (sku) { var h = 0; for (var i = 0; i < sku.length; i++) { h = (h * 31 + sku.charCodeAt(i)) % 997; } return 'ABCD'.charAt(h % 4) + (1 + h % 6) + '-' + (1 + (h >> 3) % 4); };
  // The rules of the phone layout, and what people do most with a phone in the hand.
  D.PHONE_RULES = [['menu', 'Two levels, both at the thumb', 'The bottom bar is the first level of the menu. "More" opens the rest as a sheet, with the second level under each entry.'], ['list', 'A table becomes cards', 'One record, one card: the two things you look for on top, the state as a pill, the rest behind a press.'],
    ['target', 'One main action at the thumb', 'The next thing to do with a record is one wide button at the bottom of the screen. Everything else is in a menu.'], ['layers', 'A form is a full sheet', 'A form slides up over the whole screen, one question group at a time, with Save always in reach.'],
    ['puzzle', 'The same plugin slots', 'A plugin that adds a card, a column or a step on the big screen shows it here too: a column becomes a line of the card.']];
  D.PHONE_WHO = [['box', 'A packer', ['Reads the pick list and ticks each line at the shelf', 'Scans the label and marks the parcel packed', 'Hands the parcels to the courier']], ['store', 'An owner', ['Looks at the sales of today', 'Answers what needs a look: a dispute, a return, a hold', 'Opens an order when a buyer writes']]];
  // What needs a look, in the order the Overview lists it: disputes, late orders, returns asked for, plugin updates (for a master), sold out, orders that wait for the payment, carts that were left.
  // A row: tone, icon, t (title), n (note), r (when or where), kind (order, ret, plug, out, pay, cart) and id (the order or return). The Overview and the phone read the same list.
  D.needsNow = function (sim, S) { var out = []; var add = function (tone, icon, t, n, r, kind, id) { out.push({ tone: tone, icon: icon, t: t, n: n, r: r, kind: kind, id: id || '' }); };
    sim.disputes.forEach(function (o) { add('bad', 'gavel', 'A dispute needs your answer', o.no + ' · ' + D.fm(o.total, o.cur) + ' is held by the bank', '6 days left', 'order', o.id); });
    /* a payment the provider marked: the same orders as the view "Risk to look at" of Orders */
    Object.keys(D.A_RISK || {}).forEach(function (id) { var o = D.order(id, sim); if (!o) { return; } var rk = D.aRisk(o, S); if (!rk.open) { return; } add(rk.held ? 'bad' : 'warn', 'shield', rk.held ? o.no + ' is held: the payment looks risky' : 'Look at the payment of ' + o.no, D.fm(o.total, o.cur) + ' · ' + rk.reasons[0], D.ago(o.ago), 'order', o.id); });
    sim.late.forEach(function (o) { var c = D.cust(o.cust); var hold = o.ful === 'hold'; add(hold ? 'bad' : 'warn', hold ? 'pause' : 'clock', hold ? o.no + ' is on hold' : o.no + ' is partly shipped', hold ? c.name + ' waits: ' + o.hold : c.name + ' still waits for ' + D.many(o.lines.filter(function (l) { return !l.sent; }).length, 'item'), D.ago(o.ago), 'order', o.id); });
    sim.returns.filter(function (r) { return r.state === 'requested'; }).forEach(function (r) { var o = D.order(r.order, sim); add('warn', 'undo', D.cust(o.cust).name + ' wants to send something back', o.no + ' · ' + r.why, D.ago(r.ago), 'ret', r.id); });
    var plugUp = D.plugsNow(S).filter(function (x) { return x.upd && (sim.all || x.stores.indexOf(sim.site) >= 0); });
    if (sim.master && plugUp.length) { add('info', 'puzzle', D.many(plugUp.length, 'plugin') + (plugUp.length === 1 ? ' has an update' : ' have an update'), plugUp.map(function (x) { return x.name + ' ' + x.next; }).join(' · '), 'Extend', 'plug'); }
    if (sim.out.length) { add('bad', 'box', D.many(sim.out.length, 'variant') + ' sold out', sim.out.slice(0, 2).map(function (v) { return v.name + ', ' + v.label; }).join(' · '), 'Stock', 'out'); }
    if (sim.awaiting) { add('warn', 'bank', D.many(sim.awaiting, 'order') + (sim.awaiting === 1 ? ' waits' : ' wait') + ' for the payment', 'A bank transfer or a payment at a shop. Nothing ships before the money arrives.', 'Orders', 'pay'); }
    var cs = D.cartStats(sim, S); var oc = cs.open;
    if (oc.length) { add('info', 'cart', D.many(oc.length, 'cart') + ' worth ' + sim.f(cs.openValue) + (oc.length === 1 ? ' was left' : ' were left'), oc.filter(function (c) { return !c.anon; }).length + ' of them gave an email, so a reminder can reach them', 'Carts', 'cart'); }
    return out; };

  // ---- The phone boards. One phone app is drawn on several boards: a screen lives on one board, and a press that leads to a screen of another board goes on there.
  // A screen: [its phone board, the tab of the bottom bar it belongs to, the board of the big screen, its name].
  D.PHONE_SCREENS = {
    overview: ['Mobile', 'overview', 'Main', 'Overview'], needs: ['Mobile', 'overview', 'Main', 'Needs a look'], orders: ['Mobile', 'orders', 'Orders', 'Orders'], order: ['Mobile', 'orders', 'Order', 'One order'], pack: ['Mobile', 'orders', 'Fulfilment', 'Packing'], products: ['Mobile', 'products', 'Products', 'Products'], customers: ['Mobile', 'customers', 'Customers', 'Customers'],
    live: ['MobSell', 'overview', 'Live', 'Live view'], lanes: ['MobSell', 'orders', 'Fulfilment', 'Fulfilment'], returns: ['MobSell', 'orders', 'Returns', 'Returns'], ret: ['MobSell', 'orders', 'Return', 'One return'], carts: ['MobSell', 'orders', 'Carts', 'Carts'], cart: ['MobSell', 'orders', 'Cart', 'One cart'],
    product: ['MobCat', 'products', 'Product', 'One product'], pnew: ['MobCat', 'products', 'ProductEdit', 'New product'], stock: ['MobCat', 'products', 'Stock', 'Stock'], cols: ['MobCat', 'products', 'Collections', 'Collections'], col: ['MobCat', 'products', 'Collection', 'One collection'],
    customer: ['MobBuy', 'customers', 'Customer', 'One customer'], segs: ['MobBuy', 'customers', 'Segments', 'Segments'], discs: ['MobBuy', 'more', 'Discounts', 'Discounts'], disc: ['MobBuy', 'more', 'Discount', 'One discount'],
    shipping: ['MobSet', 'more', 'Shipping', 'Shipping'], zone: ['MobSet', 'more', 'Zone', 'One zone'], pays: ['MobSet', 'more', 'Providers', 'Payments'], provider: ['MobSet', 'more', 'Provider', 'One provider'], tax: ['MobSet', 'more', 'Tax', 'Tax'], payouts: ['MobSet', 'more', 'Payouts', 'Payouts'], front: ['MobSet', 'more', 'Kit', 'Storefront'], langs: ['MobSet', 'more', 'Languages', 'Languages'], mails: ['MobSet', 'more', 'Emails', 'Emails'], settings: ['MobSet', 'more', 'Settings', 'Settings'],
    plugs: ['MobExt', 'more', 'Modules', 'Extend'], plug: ['MobExt', 'more', 'Module', 'One plugin'], flow: ['MobExt', 'more', 'Flow', 'Order flow'], rules: ['MobExt', 'more', 'Rules', 'Rules'], fields: ['MobExt', 'more', 'Fields', 'Custom fields'], dev: ['MobExt', 'more', 'Developers', 'Developers'], stores: ['MobExt', 'more', 'Stores', 'Stores'], store: ['MobExt', 'more', 'Store', 'One store'], plan: ['MobExt', 'more', 'Plan', 'Plan'] };
  // The phone boards in their order: file, short name, what is on it. D.PHONE_DRAWN: the ones that are drawn (a screen of a board that is not drawn yet opens its big screen).
  D.PHONE_BOARDS = [['Mobile', 'The day', 'Overview, what needs a look, orders, one order, packing, products, customers'], ['MobSell', 'Selling', 'Live view, fulfilment and hand-over, returns, carts'], ['MobCat', 'Catalogue', 'One product, a new product from the camera, stock and counting, collections'],
    ['MobBuy', 'Buyers and offers', 'One customer, segments, discounts and one discount'], ['MobSet', 'Set-up', 'Shipping, payments, tax, payouts, storefront, languages, emails, settings'], ['MobExt', 'Extend and stores', 'Plugins, order flow, rules, custom fields, developers, stores and the plan']];
  D.PHONE_DRAWN = ['Mobile', 'MobSell', 'MobCat', 'MobBuy', 'MobSet', 'MobExt'];
  // "More": label, icon, screen, [second level: label, screen, master only]. Under the first level: the screens that hang under a tab.
  D.PHONE_MENU = [['Discounts', 'tag', 'discs', []], ['Shipping', 'truck', 'shipping', []], ['Payments', 'card', 'pays', [['Tax', 'tax'], ['Payouts', 'payouts']]], ['Storefront', 'layout', 'front', [['Languages', 'langs'], ['Emails', 'mails']]],
    ['Extend', 'puzzle', 'plugs', [['Order flow', 'flow'], ['Rules', 'rules'], ['Custom fields', 'fields'], ['Developers', 'dev']]], ['Settings', 'cog', 'settings', [['Stores', 'stores', true], ['Plan', 'plan']]]];
  D.PHONE_UNDER = { overview: [['Live view', 'live']], orders: [['Fulfilment', 'lanes'], ['Returns', 'returns'], ['Carts', 'carts']], products: [['Collections', 'cols'], ['Stock', 'stock']], customers: [['Segments', 'segs']] };
  // The shared part of a phone board. o: { here: its file, def: the first screen of each of the four phones }.
  // Page state of a phone i: 'ms'+i its screen, 'mo'+i the record it shows, 'mb'+i where "More" goes back to. The first phone takes the hints `ph` (screen) and `id` (record) of a press on another phone board.
  D.phoneKit = function (H, o) {
    var sim = H.sim; var S = H.S; var P = H.P; var all = sim.all; var st0 = sim.store; var master = !!sim.master; var cloud = !!sim.cloud; var SC = D.PHONE_SCREENS; var here = o.here; var DEF = o.def;
    var drawn = function (b) { return D.PHONE_DRAWN.indexOf(b) >= 0; }; var nameOf = function (b) { var x = D.PHONE_BOARDS.filter(function (y) { return y[0] === b; })[0]; return x ? x[1] : b; };
    var mine = function (s) { return s === 'more' || (!!SC[s] && SC[s][0] === here); };
    var scr = function (i) { var s = i === 0 ? H.pick('ms0', 'ph', DEF[0]) : H.val('ms' + i, DEF[i]); return mine(s) ? s : DEF[i]; };
    var id = function (i) { return i === 0 ? H.pick('mo0', 'id', '') : H.val('mo' + i, ''); };
    var to = function (i, s, rec) { return function () { var p = {}; p['ms' + i] = s; if (rec) { p['mo' + i] = rec; } if (s === 'more') { var c = scr(i); p['mb' + i] = c === 'more' ? DEF[i] : c; } H.set(p); }; };
    // Where a press leads: inside this phone, to the phone board that holds the screen, or (while that board is not drawn) to the big screen.
    var jump = function (i, s, rec) { var d = SC[s];
      if (d && d[0] === here) { return { isIn: true, isOut: false, ext: false, href: '', tip: '', go: to(i, s, rec) }; }
      if (d && drawn(d[0])) { return { isIn: false, isOut: true, ext: false, href: d[0] + '.dc.html', tip: 'Goes on with the phone board "' + nameOf(d[0]) + '"', go: H.go({}, { ph: s, id: rec || '' }) }; }
      return { isIn: false, isOut: true, ext: true, href: (d ? d[2] : 'Main') + '.dc.html', tip: 'Opens on the big screen', go: H.go({}) }; };
    var needs = D.needsNow(sim, S); var storeT = all ? 'All stores, seen as master' : st0.name;
    var LOCK = 'Only the owner of this install, a master user of the CMS, opens Stores. Ask them if it is needed.';
    var tabs = function (i, s) { var root = s === 'more' ? 'more' : (SC[s] ? SC[s][1] : '');
      return D.PHONE_TABS.map(function (t) { var on = root === t[0]; var n = t[0] === 'orders' ? sim.menu.toShip : 0; var j = t[0] === 'more' ? { isIn: true, isOut: false, href: '', tip: '', go: to(i, 'more') } : jump(i, t[0]);
        return { label: t[1], icon: P[t[2]], on: on, fg: on ? '#4f4bcc' : '#6f6d68', bg: on ? '#eeedfb' : 'transparent', hasN: n > 0, n: String(n), pick: j.go, isIn: j.isIn, isOut: j.isOut, href: j.href, tip: j.tip }; }); };
    // What every screen starts from: the status bar, the header, the chips row, the bottom bar and the caption, all empty or off.
    var frame = function (i, s) { return { i: i, no: String(i + 1), time: D.date(0, true).slice(-5), store: storeT, isAll: all, tile: all ? '#f2f1fc' : st0.tile, ink: all ? '#4f4bcc' : st0.ink, icon: all ? P.store : (P[st0.icon] || P.store), topBg: s === 'more' ? '#8a8985' : '#ffffff', topFg: s === 'more' ? '#ffffff' : '#17161a',
      bell: H.say('The notification centre of the CMS opens as a full sheet, with the notices of Commerce on top.', { tone: 'info' }), hasBell: needs.length > 0, bellN: String(needs.length), tabs: tabs(i, s),
      hasHead: true, hasBack: false, noBack: true, back: function () {}, backT: 'Back', title: '', hasSubs: false, chips: [], subBtns: [], subLinks: [],
      isMore: false, closeMore: function () {}, mode: '', modeHref: 'Plan.dc.html', modeGo: H.go({}), more: [], hasPlugTab: false, plugT: '', plugN: '', plugHref: 'Modules.dc.html', plugGo: H.go({}), capT: '', capN: '', capHref: 'Main.dc.html', capLink: '', capGo: H.go({}) }; };
    var back = function (i, s, rec, word) { return { hasBack: true, noBack: false, back: to(i, s, rec), backT: 'Back to ' + (word || (SC[s] ? SC[s][3].toLowerCase() : 'the list')) }; };
    // The chips that hang under a tab (Fulfilment, Returns and Carts under Orders): a button inside this phone, or a link that goes on elsewhere.
    var under = function (i, key, skip) { var btns = []; var links = [];
      (D.PHONE_UNDER[key] || []).forEach(function (x) { if (skip && skip.indexOf(x[1]) >= 0) { return; } var j = jump(i, x[1]); if (j.isIn) { btns.push({ label: x[0], go: j.go }); } else { links.push({ label: x[0], href: j.href, go: j.go, ext: j.ext, tip: j.tip }); } });
      return { hasSubs: true, subBtns: btns, subLinks: links }; };
    // "More": the rest of the menu as a sheet, the second level under each entry.
    var more = function (i) { var plugTab = D.plugOn(S, all ? 'kiln' : st0.id, 'reviews'); var pj = jump(i, 'plug', 'reviews');
      return { isMore: true, hasHead: false, closeMore: to(i, H.val('mb' + i, DEF[i] === 'more' ? 'overview' : DEF[i])), mode: cloud ? (all ? 'On Mishka Cloud' : D.PLANS[st0.plan].name + ' plan, Mishka Cloud') : 'On your own server', modeHref: jump(i, 'plan').href, modeGo: jump(i, 'plan').go,
        more: D.PHONE_MENU.map(function (m) { var j = jump(i, m[2]); return { label: m[0], icon: P[m[1]] || P.dots, href: j.href, go: j.go, isIn: j.isIn, isOut: j.isOut, hasKids: m[3].length > 0,
          kids: m[3].map(function (k) { var lock = !!k[2] && !master; var kj = jump(i, k[1]); return { label: k[0], href: kj.href, isLink: !lock && kj.isOut, isBtn: !lock && kj.isIn, isLock: lock, go: lock ? H.say(LOCK, { tone: 'info' }) : kj.go }; }) }; }),
        hasPlugTab: plugTab, plugT: 'Reviews', plugN: 'A tab added by the plugin Product reviews', plugHref: pj.isIn ? 'Module.dc.html' : pj.href, plugGo: pj.isIn ? H.go({ plug: 'reviews' }) : (pj.ext ? H.go({ plug: 'reviews' }) : pj.go) }; };
    // The caption under a phone: [title, note, board of the big screen, link text, sel, hint].
    var cap = function (v, c) { return Object.assign(v, { capT: c[0], capN: c[1], capHref: c[2] + '.dc.html', capLink: c[3], capGo: H.go(c[4] || {}, c[5] || {}) }); };
    // The other phone boards, for the card under the phones.
    var boards = D.PHONE_BOARDS.map(function (b, k) { var on = b[0] === here; var dr = drawn(b[0]); return { no: String(k + 1), t: b[1], n: b[2], on: on, isLink: dr && !on, isHere: on, isSoon: !dr, href: b[0] + '.dc.html', go: H.go({}), bg: on ? '#f2f1fc' : '#ffffff', bd: on ? '#dcdaf7' : '#ecebe6' }; });
    var again = function () { var p = { mpk: {} }; [0, 1, 2, 3].forEach(function (i) { p['ms' + i] = DEF[i]; p['mo' + i] = ''; p['mf' + i] = ''; p['mb' + i] = ''; }); H.set(p); H.toast('The four phones are back on their first screens.', { tone: 'info' }); };
    return { scr: scr, id: id, to: to, jump: jump, frame: frame, back: back, under: under, more: more, cap: cap, boards: boards, again: again, needs: needs, storeT: storeT, mine: mine };
  };
