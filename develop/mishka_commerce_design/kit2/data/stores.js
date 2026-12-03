  // Step 6: the install as its owner sees it. The stores, the plan of each one on Mishka Cloud, what a store uses, the bill.
  // A store made with the wizard lives in the shared store as newStores [{id, name, host, cur, lang, plan, what, from}]; it has no orders yet.
  // The people of a store by role. The roles are roles of the CMS; Settings shows the same counts.
  D.TEAM = { kiln: [['Owner', 1], ['Shop manager', 2], ['Packer', 3], ['Support', 1]], matcha: [['Owner', 1], ['Shop manager', 1], ['Packer', 1], ['Support', 0]], dar: [['Owner', 1], ['Shop manager', 1], ['Packer', 2], ['Support', 1]] };
  D.teamN = function (sid) { return (D.TEAM[sid] || [['Owner', 1]]).reduce(function (a, r) { return a + r[1]; }, 0); };
  // What a plan of Mishka Cloud allows. 0 is no limit. Sample numbers: the prices and limits are not final.
  D.PLAN_CAP = { free: { products: 10, staff: 3, storageGb: 1, emails: 2000, api: 10000 }, hosted: { products: 0, staff: 15, storageGb: 20, emails: 20000, api: 500000 } };
  // A line of the plan comparison: what, Free, Hosted store.
  D.PLAN_HAS = [['Products', '10', 'No limit'], ['People of the team', '3', '15'], ['Storage for photos and files', '1 GB', '20 GB'], ['Emails a month', '2,000', '20,000'], ['Digital goods and subscriptions', 'No', 'Yes'], ['Your own domain', 'Yes', 'Yes'],
    ['Backups', 'Every week', 'Every day, kept 30 days'], ['Support', 'Community', 'By email, within a working day']];
  // What a store used in 30 days besides orders: storage in GB and API calls. Emails are counted from the orders, as the Emails board does.
  D.USE = { kiln: { storageGb: 6.4, api: 48200 }, matcha: { storageGb: 0.7, api: 3100 }, dar: { storageGb: 3.1, api: 21900 } };
  // The emails of a store: the one that asks for a review is there only while the plugin Product reviews is on.
  D.mailsOf = function (S, sid) { return D.MAILS.filter(function (x) { return x[0] !== 'review' || D.plugOn(S, sid, 'reviews'); }); };
  D.mailsSent = function (S, sid, v) { return D.mailsOf(S, sid).filter(function (x) { return D.cfg(S, sid, 'mailOn:' + x[0], x[5]); }).reduce(function (a, x) { return a + Math.round(v.orders30 * x[3] / 100); }, 0); };
  // The meters of one store: [key, name, used, limit (0 is no limit), unit, the board that explains it]. v: sim.per[sid].
  // full: used is the limit or more. near: 80% of the limit or more, but not at it. over: past the limit. A products meter counts drafts too; note says how many are on sale.
  D.useNow = function (S, sid, v) { var s = D.store(sid); var cap = D.PLAN_CAP[s.plan]; var u = D.USE[sid]; var drafts = v.productsAll - v.productsLive;
    var notes = { products: D.n(v.productsLive) + ' on sale' + (drafts ? ', ' + D.many(drafts, 'draft') : '') };
    return [['products', 'Products', v.productsAll, cap.products, '', 'Products'], ['staff', 'People of the team', D.teamN(sid), cap.staff, '', 'Settings'], ['storage', 'Storage', u.storageGb, cap.storageGb, 'GB', 'Products'],
      ['emails', 'Emails, 30 days', D.mailsSent(S, sid, v), cap.emails, '', 'Emails'], ['api', 'API calls, 30 days', u.api, cap.api, '', 'Developers']].map(function (m) { var pct = m[3] ? Math.min(100, Math.round(m[2] / m[3] * 100)) : 0;
      var full = !!m[3] && m[2] >= m[3]; var near = !!m[3] && !full && m[2] >= m[3] * 0.8;
      return { id: m[0], k: m[1], used: m[2], cap: m[3], unit: m[4], file: m[5], pct: pct, noCap: !m[3], full: full, near: near, over: !!m[3] && m[2] > m[3], note: notes[m[0]] || '',
        tone: full ? 'bad' : (near ? 'warn' : 'ok'), bar: full ? '#c8546d' : (near ? '#e0a23a' : '#6d69e6') }; }); };
  // One way to word the meters of a store against its plan, for every board: how many are at the limit, how many close to it.
  D.useWord = function (use) { var full = use.filter(function (m) { return m.full; }).length; var near = use.filter(function (m) { return m.near; }).length;
    return { full: full, near: near, any: full + near > 0, tone: full ? 'bad' : (near ? 'warn' : 'ok'),
      text: full ? 'At ' + D.many(full, 'limit') + ' of the plan' + (near ? ' and close to ' + near + ' more' : '') : (near ? 'Close to ' + D.many(near, 'limit') + ' of the plan' : 'Within the limits of the plan'),
      short: full ? D.many(full, 'limit') + ' reached' + (near ? ', ' + near + ' close' : '') : (near ? 'Close to ' + D.many(near, 'limit') : 'Within its limits') }; };
  // The address of a store: what a person types, made plain (no https://, no path, lower case), and whether it is a domain. A label never starts or ends with a hyphen.
  D.hostOf = function (v) { return String(v || '').trim().toLowerCase().replace(/^https?:\/\//, '').replace(/[\/?#].*$/, '').replace(/\.$/, ''); };
  D.hostOk = function (h) { var p = String(h).split('.'); return p.length >= 2 && h.length <= 253 && /^[a-z]{2,}$/.test(p[p.length - 1]) && p.every(function (l) { return /^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$/.test(l); }); };
  // The owner of the install: closing a store is confirmed from this address.
  D.OWNER_MAIL = 'master@example.com';
  // The setup of a store, step by step, read from the boards that hold each part. A new store starts with all of them open.
  D.setupSteps = function (S, sid, v) { var sum = D.setupSum(S, sid); var tax = D.taxNow(S, sid, v);
    return [['products', 'Add a product', v.productsLive > 0, D.many(v.productsLive, 'product') + ' on sale', 'Products'], ['shipping', 'Say where you deliver', sum.zones > 0 && sum.rates > 0, D.many(sum.zones, 'zone') + ', ' + D.many(sum.rates, 'rate'), 'Shipping'],
      ['pay', 'Connect a way to be paid', sum.provs > 0, sum.provs ? sum.provNames.join(' and ') : 'No provider yet', 'Providers'], ['tax', 'Check the tax', true, tax.incl ? 'Prices include tax' : 'Tax is added at the checkout', 'Tax'],
      ['front', 'Put the shop on a page', true, 'Shop pages made, in the page builder', 'Kit'], ['mail', 'Send from your own address', !!D.cfg(S, sid, 'dmarc', sid !== 'matcha'), D.cfg(S, sid, 'dmarc', sid !== 'matcha') ? 'Your domain is proven' : 'Still sent from the address of the CMS', 'Emails'],
      ['order', 'Take a first order', v.ordersTotal > 0, D.n(v.ordersTotal) + ' so far', 'Orders']].map(function (x) { return { id: x[0], t: x[1], done: !!x[2], n: x[3], file: x[4] }; }); };
  // The plan a store moves to with the next bill (key planNext {sid: plan id or false}), or null. It never applies to a store that is being set up.
  D.planNext = function (S, sid, now) { var n = ((S || {}).planNext || {})[sid]; return n && n !== now && D.PLANS[n] ? D.PLANS[n] : null; };
  D.planNextText = function (x) { return x.next ? x.next.name + ' from ' + D.CLOUD_CARD.day : ''; };
  // Every store of the install with its state. A store made with the wizard comes last, with nothing in it yet.
  D.storesNow = function (sim, S) { S = S || {};
    var old = D.STORES.map(function (s) { var v = sim.per[s.id]; var plan = D.PLANS[s.plan]; var steps = D.setupSteps(S, s.id, v); var paused = !!D.cfg(S, s.id, 'paused', false); var use = D.useNow(S, s.id, v);
      return { id: s.id, name: s.name, host: s.host, what: s.what, cur: s.cur, langs: D.langsNow(S, s.id), dir: s.dir, tile: s.tile, ink: s.ink, icon: s.icon, plan: plan, planId: s.plan, made: false, state: paused ? 'paused' : 'open', stateText: paused ? 'Paused' : 'Open', stateTone: paused ? 'warn' : 'ok',
        today: v.today, ordersToday: v.ordersToday, gross30: v.gross30, orders30: v.orders30, usd30: v.gross30 * D.CUR[s.cur].usd, toShip: v.toShip, low: v.low.length + v.out.length, products: v.productsAll, live: v.productsLive, customers: v.customers, team: D.teamN(s.id),
        fee: v.feeMonth, feeUsd: v.feeMonth * D.CUR[s.cur].usd, steps: steps, done: steps.filter(function (x) { return x.done; }).length, use: use, limits: D.useWord(use), plugs: D.plugSum(S, s.id).on, next: D.planNext(S, s.id, s.plan), v: v }; });
    var made = (S.newStores || []).map(function (n) { var plan = D.PLANS[n.plan] || D.PLANS.free;
      return { id: n.id, name: n.name, host: n.host, what: n.what || 'a new store', cur: n.cur, langs: [n.lang], dir: 'ltr', tile: '#f2f1ec', ink: '#5c5a54', icon: 'store', plan: plan, planId: plan.id, made: true, state: 'setup', stateText: 'Being set up', stateTone: 'info',
        today: 0, ordersToday: 0, gross30: 0, orders30: 0, usd30: 0, toShip: 0, low: 0, products: 0, live: 0, customers: 0, team: 1, fee: 0, feeUsd: 0, steps: [], done: 0, use: [], limits: D.useWord([]), plugs: 0, next: null, v: null,
        from: String(n.from || 'empty'), woo: n.woo || '', readyT: 'Its address answers in a few minutes, with its certificate. The steps open then.' }; });
    return old.concat(made); };
  D.storeSum = function (sim, S) { var all = D.storesNow(sim, S); return { stores: all.length, open: all.filter(function (x) { return x.state === 'open'; }).length, paused: all.filter(function (x) { return x.state === 'paused'; }).length, setup: all.filter(function (x) { return x.state === 'setup'; }).length,
    hosted: all.filter(function (x) { return x.planId === 'hosted'; }).length, free: all.filter(function (x) { return x.planId === 'free'; }).length, usd30: all.reduce(function (a, x) { return a + x.usd30; }, 0), orders30: all.reduce(function (a, x) { return a + x.orders30; }, 0), team: all.reduce(function (a, x) { return a + x.team; }, 0) }; };
  // The bill of Mishka Cloud, in USD, from the rows of D.storesNow that the reader may see. One function for every board.
  // The month of the bill: its name, how many of its days have passed (today included), how many it has, and the day it is charged.
  D.billMonth = function () { var c = D.CLOUD_CARD; var p = String(c.month).split(' '); var mi = D.MONTHS.indexOf(p[0]); var dim = new Date(Number(p[1]), mi + 1, 0).getDate();
    return { name: c.month, short: p[0], dom: Number(String(D.day(0)).split(' ')[1]), dim: dim, from: D.day((Number(String(D.day(0)).split(' ')[1]) - 1) * 1440), to: D.day(0), charged: c.day }; };
  // A line for each store: price (the plan of the month, nothing while the store is being set up), fee30 (the fee on the payments of the last 30 days through a provider),
  // soFar (the plan and the fee on the days of this month that have passed) and forecast (the bill charged on the first of next month, at the pace of the last 30 days).
  // Every sum is the sum of the rounded lines, so a total always adds up to what is shown.
  D.billNow = function (stores) { var M = D.billMonth(); var r2 = function (n) { return Math.round(n * 100) / 100; }; var sum = function (ls, k) { return r2(ls.reduce(function (a, l) { return a + l[k]; }, 0)); };
    var lines = stores.map(function (x) { var c = D.CUR[x.cur] || D.CUR.USD; var rc = function (n) { var m = Math.pow(10, c.dec); return Math.round(n * m) / m; }; var on = !x.made;
      var gross = on ? x.v.days.slice(-M.dom).reduce(function (a, n) { return a + n; }, 0) : 0; var feeSoFar = on ? rc(gross * D.byProv(x.id) * x.plan.fee / 100) : 0;
      var price = on ? x.plan.price : 0; var fee30Usd = r2(x.feeUsd); var feeSoFarUsd = r2(feeSoFar * c.usd); var feeFcUsd = r2(x.feeUsd * M.dim / 30);
      return { id: x.id, name: x.name, plan: x.plan.name, planPrice: x.plan.price, price: price, feePct: x.plan.fee, cur: x.cur, starts: !on, next: x.next || null,
        fee30: x.fee, fee30Usd: fee30Usd, feeSoFar: feeSoFar, feeSoFarUsd: feeSoFarUsd, soFar: r2(price + feeSoFarUsd), feeFcUsd: feeFcUsd, forecast: r2(price + feeFcUsd) }; });
    return { lines: lines, month: M, plans: sum(lines, 'price'), fees30: sum(lines, 'fee30Usd'), soFar: { fees: sum(lines, 'feeSoFarUsd'), total: sum(lines, 'soFar') }, forecast: { fees: sum(lines, 'feeFcUsd'), total: sum(lines, 'forecast') } }; };
  // The paid bills, newest first: month, number of the invoice (one for the whole install), the fee of that month against the last 30 days (sales move with the season), state.
  D.BILLS = [['November 2026', 'MC-2611-0418', 0.94, 'Paid'], ['October 2026', 'MC-2610-0391', 0.88, 'Paid'], ['September 2026', 'MC-2609-0377', 0.81, 'Paid'], ['August 2026', 'MC-2608-0352', 0.79, 'Paid'], ['July 2026', 'MC-2607-0330', 0.84, 'Paid']];
  // The paid bills for the lines of D.billNow: a line for each store that was open then, and sums of the rounded lines. With one store, each bill is that store's part of the invoice.
  D.billsPast = function (bill) { var r2 = function (n) { return Math.round(n * 100) / 100; };
    return D.BILLS.map(function (b) { var lines = bill.lines.filter(function (l) { return !l.starts; }).map(function (l) { var fee = r2(l.fee30Usd * b[2]); return { id: l.id, name: l.name, plan: l.plan, price: l.planPrice, fee: fee, total: r2(l.planPrice + fee) }; });
      var sum = function (k) { return r2(lines.reduce(function (a, l) { return a + l[k]; }, 0)); };
      return { month: b[0], no: b[1], lines: lines, plans: sum('price'), fees: sum('fee'), total: sum('total'), state: b[3] }; }); };
  // The versions of a self-hosted install: package, installed, newest.
  D.VERSIONS = [['Mishka CMS', '0.0.5', '0.0.5'], ['Mishka Commerce', '0.1.0', '0.1.0'], ['Mishka Pay', '1.4.2', '1.4.2'], ['Mishka Installer', '0.1.4', '0.1.4']];
  // The form that makes a store: Stores opens it, and so can any other board.
  D.STORE_CURS = [['USD', 'US dollar'], ['EUR', 'Euro'], ['GBP', 'Pound sterling'], ['JPY', 'Japanese yen'], ['AED', 'UAE dirham'], ['CAD', 'Canadian dollar'], ['AUD', 'Australian dollar']];
  ['EUR:€:1.08', 'GBP:£:1.27', 'CAD:CA$:0.73', 'AUD:A$:0.66'].forEach(function (x) { var p = x.split(':'); if (!D.CUR[p[0]]) { D.CUR[p[0]] = { sym: p[1], dec: 2, usd: Number(p[2]) }; } }); // a new store can sell in these too
  D.STORE_LANGS = ['English', 'Español', 'Français', 'Deutsch', '日本語', 'العربية', 'Italiano', 'Português'];
