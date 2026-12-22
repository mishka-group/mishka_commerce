  // Step 3: parcels, returns, carts, customers and discounts. All of it is read from the same orders as the other boards.
  D.carrier = function (o) { return o.abroad ? 'DHL Express' : { kiln: 'USPS', matcha: 'Yamato Transport', dar: 'Aramex' }[o.store]; };
  D.kg = function (g) { return g >= 1000 ? (g / 1000).toFixed(1) + ' kg' : g + ' g'; };
  D.lineName = function (l) { return l.name + (l.label !== 'One size' && l.label !== 'One set' ? ', ' + l.label : ''); };
  D.usdOf = function (sim, cur) { return sim.all ? D.CUR[cur].usd : 1; };
  // Change an order from any board: the same shape the Order page writes, so its timeline shows the step.
  D.setOrd = function (H, list, patch, ev, plug) { var ord = Object.assign({}, H.now().ord || {});
    list.forEach(function (o) { var was = ord[o.id] || {}; var p = D.stamp(o, typeof patch === 'function' ? patch(o) : patch); var e = typeof ev === 'function' ? ev(o) : ev; ord[o.id] = Object.assign({}, was, p, { did: (was.did || []).concat(e ? [{ t: e[0], n: e[1], at: Date.now(), plug: plug || '' }] : []) }); }); H.put({ ord: ord }); };
  // An Undo that takes back one change and only that one: like H.back, and when a newer change wrote the same thing since (an order moved on, a return was refunded), it leaves it as it is and says so.
  D.undoOwn = function (H, was, keys) { var after = H.now(); var undo = H.back(was, keys); var SKIP = { sel: 1, hint: 1, selAt: 1, moves: 1 }; var js = function (v) { return JSON.stringify(v); }; var isObj = function (v) { return !!v && typeof v === 'object' && !Array.isArray(v); }; var leaves = [];
    var walk = function (a, b, path) { if ((isObj(a) || a === undefined) && isObj(b)) { Object.keys(Object.assign({}, a || {}, b)).forEach(function (k) { walk((a || {})[k], b[k], path.concat([k])); }); return; } if (Array.isArray(a) || Array.isArray(b)) { return; } if (js(a) !== js(b)) { leaves.push([path, js(b)]); } };
    Object.keys(Object.assign({}, was || {}, after)).forEach(function (k) { if (SKIP[k] || (keys && keys.indexOf(k) < 0)) { return; } walk((was || {})[k], after[k], [k]); });
    return function () { var now = H.now(); var moved = leaves.some(function (l) { var v = now; l[0].forEach(function (k) { v = v === null || v === undefined ? undefined : v[k]; }); return js(v) !== l[1]; });
      if (moved) { H.toast('It changed again after this message, so Undo leaves it as it is now.', { tone: 'warn' }); return; } undo(); }; };
  // The moment a parcel was handed over or arrived, when it happened here: the timelines then read the real time.
  D.stamp = function (o, p) { p = Object.assign({}, p || {}); if (p.ful === 'shipped' && o.ful !== 'shipped' && !p.shippedAt) { p.shippedAt = Date.now(); } if (p.ful === 'delivered' && o.ful !== 'delivered' && !p.deliveredAt) { p.deliveredAt = Date.now(); } return p; };
  // When each step of a parcel happened, as a share of the age of its order: label, picked up, in transit, out for delivery, delivered.
  // Order, Shipment, Return and Customer all read these, so a parcel has one time everywhere.
  D.PAT = [0.82, 0.7, 0.5, 0.4, 0.35];
  var minsSince = function (ms) { return Math.max(0, (Date.now() - ms) / 60000); };
  D.shippedAgo = function (o) { return o.shippedAt ? minsSince(o.shippedAt) : o.ago * D.PAT[1]; };
  D.deliveredAgo = function (o) { return o.deliveredAt ? minsSince(o.deliveredAt) : Math.min(o.ago * D.PAT[4], o.shippedAt ? minsSince(o.shippedAt) : Infinity); };
  // The lanes of Fulfilment. The Overview pipeline, the menu badge and the tabs of Orders count with the same lanes.
  // To ship = to pick + to pack. A partly shipped order is on its way (its first parcel is), an order on hold is its own lane.
  // Is the plugin Warehouse on in a store: the same answer as D.plugOn(S, sid, 'warehouse'), kept here so the lanes need no other file. S: the shared store, or the one of the last D.sim.
  D.whOn = function (S, sid) { S = S || D._S || {}; if ((S.plugGone || []).indexOf('warehouse') >= 0) { return false; } var k = (S.plug || {})[sid + ':warehouse']; return k === undefined ? sid === 'kiln' : !!k; };
  D.lanes = function (orders, S) {
    var payable = function (o) { return o.pay === 'paid' || o.pay === 'cod' || o.pay === 'partial'; };
    var isPicked = function (o) { return !D.whOn(S, o.store) || o.picked || o.ago > 25; }; // the Warehouse plugin adds "To pick" wherever it is switched on
    var open = orders.filter(function (o) { return o.ful === 'new' && payable(o); });
    return { pick: open.filter(function (o) { return !isPicked(o); }), pack: open.filter(isPicked), packed: orders.filter(function (o) { return o.ful === 'packed'; }), way: orders.filter(function (o) { return o.ful === 'shipped' || o.ful === 'part'; }), done: orders.filter(function (o) { return o.ful === 'delivered'; }), hold: orders.filter(function (o) { return o.ful === 'hold'; }), open: open };
  };
  // A parcel is read from its order: one order, one parcel (a partly shipped order has its first parcel on the road).
  D.PSTEPS = [['Label made', 'tag'], ['Picked up', 'box'], ['In transit', 'truck'], ['Out for delivery', 'pin'], ['Delivered', 'home']];
  D.PSTATE = st({ label: ['warn', 'Waits for the courier'], moving: ['info', 'On its way'], out: ['info', 'Out for delivery'], quiet: ['bad', 'No scan for a while'], delivered: ['ok', 'Delivered'], back: ['mute', 'Came back'] });
  D.parcel = function (o) {
    if (['packed', 'part', 'shipped', 'delivered', 'returned'].indexOf(o.ful) < 0 || (o.ful === 'packed' && !D.hasLabel(o))) { return null; }
    var s = D.store(o.store); var c = D.cust(o.cust); var car = D.carrier(o); var a = o.ago; var sa = o.shippedAt ? minsSince(o.shippedAt) : -1;
    var step = o.ful === 'packed' ? 1 : (o.ful === 'delivered' || o.ful === 'returned' ? 5 : (o.ful === 'part' ? 3 : (sa >= 0 ? (sa < 240 ? 2 : 3) : (a < 240 ? 2 : (a > 1400 && !o.abroad ? 4 : 3)))));
    var quiet = o.ful === 'shipped' && sa < 0 && a > 900 && a < 1400;
    var at = D.PAT.map(function (k) { return a * k; }); if (sa >= 0) { at[1] = sa; at[2] = sa * 0.6; at[3] = sa * 0.3; at[0] = Math.max(sa, at[0]); }
    if (step === 5) { at[4] = D.deliveredAgo(o); for (var q = 0; q < 4; q++) { at[q] = Math.max(at[q], at[4]); } }
    var state = o.ful === 'returned' ? 'back' : (step === 5 ? 'delivered' : (step === 1 ? 'label' : (quiet ? 'quiet' : (step === 4 ? 'out' : 'moving'))));
    var where = [s.name + ', ' + s.city, s.city, o.abroad ? 'Left ' + String(s.country).replace(/^the /, '') + ', through customs' : 'Sorting centre', c.city, 'Handed over at the door'];
    var lines = o.ful === 'part' ? o.lines.filter(function (l) { return l.sent; }) : o.lines; if (!lines.length) { lines = o.lines; }
    return { id: o.id, o: o, store: o.store, cust: c, carrier: car, track: D.tracking(o), step: step, state: state, quiet: quiet, exp: o.shipId === 'exp', lines: lines, grams: lines.reduce(function (x, l) { return x + l.grams; }, 0), cost: D.labelCost(o), eta: o.eta, service: o.shipName,
      events: D.PSTEPS.map(function (p, i) { return { t: i === 1 ? 'Picked up by ' + car : p[0], n: where[i], ago: at[i], done: i < step, icon: p[1] }; }) };
  };
  D.parcels = function (sim) { return sim.orders.map(D.parcel).filter(Boolean); };
  // Returns: the open ones come from the orders, the finished ones are history.
  D.RET_MORE = { kiln: [['rt5', 'kiln10464', 'Sent back unopened', 'refunded', 5200], ['rt6', 'kiln10468', 'One mug arrived chipped', 'refunded', 1850]], matcha: [['rt7', 'matcha3119', 'The bowl arrived cracked', 'refunded', 11500]], dar: [] };
  D.RET_INFO = {
    rt1: { cat: 'faulty', wants: 'swap', line: 0, qty: 1, photos: 2, note: 'The lid rocks when I pour. Could I get another one?' }, rt2: { cat: 'damaged', wants: 'money', line: 0, qty: 1, photos: 3, note: 'One of the six mugs has a crack along the handle.' },
    rt3: { cat: 'mistake', wants: 'swap', line: 0, qty: 1, photos: 0, note: 'I wanted the steel one. Can I swap it?' }, rt5: { cat: 'mind', wants: 'money', line: 0, qty: 1, photos: 0, note: 'It was a gift and they already have one.' },
    rt6: { cat: 'damaged', wants: 'money', line: 1, qty: 1, photos: 2, note: 'One mug arrived chipped at the rim.', keep: true }, rt7: { cat: 'damaged', wants: 'money', line: 0, qty: 1, photos: 4, note: 'The bowl in the set arrived cracked.' } };
  D.RCAT = { faulty: 'Faulty', damaged: 'Damaged on the way', mistake: 'Ordered by mistake', mind: 'Changed their mind', late: 'Came too late', other: 'Not as described' };
  D.RWANT = { money: 'Money back', swap: 'Another one', credit: 'Store credit' };
  D.RSTATE = st({ requested: ['warn', 'Needs your answer'], approved: ['info', 'Approved, label sent'], received: ['warn', 'Back here, to settle'], refunded: ['ok', 'Refunded'], swapped: ['ok', 'Replaced'], declined: ['mute', 'Declined'] });
  D.RSTEP = { requested: 1, approved: 2, received: 3, refunded: 4, swapped: 4, declined: 4 };
  D.RET_30 = { kiln: [['damaged', 5], ['mind', 4], ['faulty', 2], ['mistake', 1], ['other', 1]], matcha: [['damaged', 2], ['mind', 1]], dar: [['mistake', 2], ['late', 1]] };
  D.RET_RULES = { days: 30, pays: 'store', restock: true };
  // The words of the buyer for a return, the same on the order, the return and the phone.
  D.retWords = function (r) { var t = String(((D.RET_INFO[r.id] || {}).note) || r.why || '').trim(); return /[.!?]$/.test(t) ? t : t + '.'; };
  D.returnsAll = function (sim, S) { var rt = (S && S.rt) || {}; var more = [];
    sim.ids.forEach(function (id) { D.RET_MORE[id].forEach(function (r) { more.push({ id: r[0], order: r[1], why: r[2], state: rt[r[0]] || r[3], ago: r[4] + 0, store: id }); }); });
    return sim.returns.concat(more).map(function (r) { var o = D.order(r.order, sim); var info = D.RET_INFO[r.id] || { cat: 'other', wants: 'money', line: 0, qty: 1, photos: 0, note: r.why }; var l = o ? (o.lines[info.line] || o.lines[0]) : null;
      return Object.assign({}, r, { o: o, info: info, line: l, cust: o ? D.cust(o.cust) : null, amount: l ? l.price * info.qty : 0, cur: o ? o.cur : 'USD', open: ['requested', 'approved', 'received'].indexOf(r.state) >= 0 }); }).filter(function (r) { return r.o; }).sort(function (a, b) { return a.ago - b.ago; });
  };
  // Carts that were left: what is in each, and what the reminder did.
  D.CART_LINES = { kiln: [[['plates', 0, 1]], [['mug', 1, 2]], [['plates', 1, 1], ['mug', 3, 1]], [['dripper', 2, 1]], [['mug', 0, 1], ['cups', 0, 1]], [['vase', 0, 1]]], matcha: [[['starter', 0, 1]], [['matcha', 0, 1]]], dar: [[['dallah', 0, 1]], [['guji', 0, 1]], [['blend', 1, 1]]] };
  D.CART_INFO = { kiln: [['Phone', 'social', '', 12], ['Computer', 'search', '', 4], ['Phone', 'mail', 'SPRING', 9], ['Phone', 'social', '', 2], ['Computer', 'direct', '', 14], ['Phone', 'search', '', 1]], matcha: [['Phone', 'direct', '', 7], ['Computer', 'search', '', 3]], dar: [['Phone', 'social', '', 6], ['Phone', 'social', '', 2], ['Computer', 'direct', 'RAMADAN', 11]] };
  D.CSTAGE = { cart: ['Cart', 0], shipping: ['Shipping', 2], payment: ['Payment', 3] };
  D.CSTATE = st({ open: ['warn', 'No reminder yet'], mailed: ['info', 'Reminder sent'], anon: ['mute', 'No email'], won: ['ok', 'Won back'] });
  D.cartsNow = function (sim, S) { var ov = (S && S.cart) || {};
    return (sim.cartsAll || sim.carts).map(function (c) { var i = Number(c.id.split('-c')[1]); var x = ov[c.id] || {}; var info = D.CART_INFO[c.store][i] || ['Phone', 'direct', '', 3]; var known = D.customers.filter(function (k) { return k.email === c.who; })[0];
      var lines = (D.CART_LINES[c.store][i] || []).map(function (l) { var p = D.prod(l[0]); var v = p.variants[l[1]] || p.variants[0]; return { prod: p.id, name: p.name, label: v.label, sku: v.sku, price: v.price, qty: l[2], total: v.price * l[2], sw: v.sw, icon: p.icon }; });
      var mailed = c.mailed || !!x.mailed; var anon = c.who === 'a visitor';
      return Object.assign({}, c, { i: i, lines: lines, known: known || null, anon: anon, mailed: mailed, mailed0: !!c.mailed, order: x.order || '', state: x.won ? 'won' : (anon ? 'anon' : (mailed ? 'mailed' : 'open')), dev: info[0], from: info[1], code: info[2], mins: info[3], gone: !!x.gone, offer: x.offer || '', mailedAgo: x.mailed ? 0 : (c.mailed ? Math.max(5, c.ago - 60) : -1), opened: c.mailed && i % 2 === 0 }); }).filter(function (c) { return !c.gone; });
  };
  // The numbers of the carts, the same on Carts, the Overview and the bell: open carts, reminders, carts won back.
  D.cartStats = function (sim, S) { var dh = D.dash(sim, '30'); var list = D.cartsNow(sim, S); var u = function (c) { return c.value * D.usdOf(sim, c.cur); };
    var open = list.filter(function (c) { return c.state !== 'won'; }); var won = list.filter(function (c) { return c.state === 'won'; }); var sentNow = list.filter(function (c) { return c.mailed && !c.mailed0; }).length;
    var wonBefore = dh.recovered * sim.avg * 1.12;
    return { list: list, open: open, openValue: open.reduce(function (a, c) { return a + u(c); }, 0), won: won, left: dh.leftCarts, reminded: Math.round(dh.leftCarts * 0.44) + sentNow,
      recovered: dh.recovered + won.length, wonMoney: wonBefore + won.reduce(function (a, c) { return a + u(c); }, 0), rate: dh.recovered / Math.max(1, dh.leftCarts) * 100 };
  };
  // Customers: counted from the orders on the boards, plus what each one bought before the sample starts.
  D.CGROUP = st({ best: ['ok', 'Best buyer'], back: ['info', 'Returning'], fresh: ['warn', 'New'], risk: ['bad', 'At risk'], none: ['mute', 'No order yet'] });
  D.CTAGS = { zoe: ['Studio'], kenji: ['Studio', 'Wholesale ask'], maya: ['Newsletter'], haruka: ['Tea club'], layla: ['Cafe'], yusuf: ['Cafe'] };
  D.custRow = function (c, sim, S) { var x = ((S && S.cust) || {})[c.id] || {}; var s = D.store(c.store); var k = 0; for (var i = 0; i < c.id.length; i++) { k = (k * 31 + c.id.charCodeAt(i)) % 997; }
    var mine = sim.per[c.store] ? sim.per[c.store].rows.filter(function (o) { return o.cust === c.id; }) : []; var good = mine.filter(function (o) { return ['paid', 'cod', 'partial', 'disputed'].indexOf(o.pay) >= 0; });
    var guest = c.id.indexOf('g:') === 0 || c.id.indexOf('n:') === 0; var added = c.id.indexOf('n:') === 0; var before = guest || c.lead ? 0 : (c.quiet ? 3 : (c.since > 200 ? 2 + k % 6 : (c.since > 60 ? 1 + k % 3 : 0)));
    var n = good.length + before; var spent = good.reduce(function (a, o) { return a + o.total - o.refunded; }, 0) + before * s.aov * (0.8 + (k % 50) / 100);
    var last = good.length ? Math.min.apply(null, good.map(function (o) { return o.ago; })) : (before ? (c.quiet ? 71 : 20 + k % 20) * 1440 : -1);
    var group = n === 0 ? 'none' : (n >= 7 ? 'best' : (last > 45 * 1440 && n >= 2 ? 'risk' : (n >= 2 ? 'back' : 'fresh')));
    return { c: c, id: c.id, store: c.store, cur: s.cur, orders: mine, n: n, spent: spent, avg: n ? spent / n : 0, last: last, group: group, guest: guest, added: added, mail: x.mail === undefined ? (added ? false : k % 10 < 7) : x.mail, tags: x.tags || D.CTAGS[c.id] || [], note: x.note || '', blocked: !!x.blocked, since: c.since };
  };
  [['ada', 'kiln', 'Ada Whitfield', 'ada.whitfield@example.com', '415 Juniper Street', 'Seattle', 'WA', '98104', 'US', 'United States', 0, 3, '', 'lead'], ['george', 'kiln', 'George Abara', 'george@abara.example', '88 Cedar Lane', 'Austin', 'TX', '78701', 'US', 'United States', 8, 310, '', 'quiet'], ['clara', 'kiln', 'Clara Jensen', 'clara.jensen@example.dk', 'Nansensgade 41', 'Copenhagen', '', '1366', 'DK', 'Denmark', 0, 190, '', 'quiet'],
    ['aoi', 'matcha', 'Aoi Fujita', 'aoi.fujita@example.jp', '中区 栄 3-4-5', 'Nagoya', '', '460-0008', 'JP', 'Japan', 10, 5, '藤田 葵', 'lead'], ['salma', 'dar', 'Salma Idris', 'salma.idris@example.ae', 'Al Nahda 1, Building 7', 'Dubai', '', '', 'AE', 'United Arab Emirates', 5, 260, 'سلمى إدريس', 'quiet']]
    .forEach(function (c) { D.customers.push({ id: c[0], store: c[1], name: c[2], email: c[3], street: c[4], city: c[5], region: c[6], zip: c[7], cc: c[8], country: c[9], rate: c[10], since: c[11], local: c[12], lead: c[13] === 'lead', quiet: c[13] === 'quiet' }); });
  D.custRows = function (sim, S) { var made = ((S && S.newCust) || []); return D.customers.concat(made.filter(function (m) { return !D.customers.some(function (c) { return c.id === m.id; }); })).filter(function (c) { return sim.ids.indexOf(c.store) >= 0; }).map(function (c) { return D.custRow(c, sim, S); }); };
  // Discounts: codes a buyer types and offers that apply by themselves.
  D.DKIND = { pct: ['Percent off', 'percent'], amount: ['Money off', 'coin'], ship: ['Free delivery', 'truck'] };
  D.DSTATE = st({ active: ['ok', 'Active'], paused: ['warn', 'Paused'], scheduled: ['info', 'Scheduled'], ended: ['mute', 'Ended'], draft: ['mute', 'Draft'] });
  D.discBase = function (s) { var th = D.SHIP[s.id][0][4]; var five = { USD: 5, JPY: 500, AED: 20 }[s.cur]; var min = { USD: 40, JPY: 5000, AED: 150 }[s.cur];
    return [
      { id: s.id + '-welcome', code: 'WELCOME10', kind: 'pct', val: 10, first: true, once: true, min: 0, limit: 0, state: 'active', from: 240, to: -1, share: 0.061, lift: 0.92, name: '10% off a first order' },
      { id: s.id + '-studio', code: 'STUDIO15', kind: 'pct', val: 15, first: false, once: false, min: min * 3, limit: 0, state: 'active', from: 180, to: -1, share: 0.018, lift: 1.9, group: 'Studio', name: '15% off for studios and cafes' },
      { id: s.id + '-free', code: '', kind: 'ship', val: 0, first: false, once: false, min: th, limit: 0, state: 'active', from: 400, to: -1, share: 0.34, lift: 1.42, name: 'Free delivery from ' + D.fm(th, s.cur) },
      { id: s.id + '-winter', code: 'WINTER20', kind: 'pct', val: 20, first: false, once: true, min: min, limit: 500, state: 'scheduled', from: -8, to: -24, share: 0, lift: 1, name: '20% off for the winter sale' },
      { id: s.id + '-friday', code: 'FRIDAY25', kind: 'pct', val: 25, first: false, once: true, min: 0, limit: 300, state: 'ended', from: 6, to: 2, share: 0, lift: 1.3, used: { USD: 42, JPY: 26, AED: 61 }[s.cur], name: '25% off on Black Friday' },
      { id: s.id + '-thanks', code: 'THANKS', kind: 'amount', val: five, first: false, once: true, min: min, limit: 100, state: 'draft', from: 0, to: -1, share: 0, lift: 1, name: D.fm(five, s.cur) + ' off as a thank you' }
    ].map(function (d) { d.store = s.id; d.cur = s.cur; d.auto = !d.code; return d; });
  };
  D.discsNow = function (sim, S) { var ov = (S && S.disc) || {}; var out = [];
    sim.ids.forEach(function (id) { var s = D.store(id); var v = sim.per[id];
      D.discBase(s).concat(((S && S.newDiscs) || []).filter(function (d) { return d.store === id; })).forEach(function (d0) { var d = Object.assign({}, d0, ov[d0.id] || {}); if (d.deleted) { return; }
        var live = v.rows.filter(function (o) { return d.code && o.coupon === d.code; });
        var uses = d.used !== undefined ? d.used : Math.round(v.orders30 * (d.share || 0)) + (d0.made ? live.length : 0); var sales = uses * (v.gross30 / Math.max(1, v.orders30)) * (d.lift || 1);
        var given = d.kind === 'ship' ? uses * D.SHIP[id][0][3] : (d.kind === 'amount' ? uses * d.val : sales * d.val / (100 - d.val));
        out.push(Object.assign(d, { uses: uses, sales: sales, given: given, orders: live })); }); });
    return out;
  };
  // The discounts of the last 30 days in one sum: every code or offer that was used, also one that is paused or ended since.
  // Discounts, the Overview card "Discount codes" and "Where the money goes" all read this. Money is in the currency of the view.
  D.discSum = function (sim, S) { var list = D.discsNow(sim, S).filter(function (d) { return d.uses > 0; }); var u = function (d) { return D.usdOf(sim, d.cur); };
    var uses = list.reduce(function (a, d) { return a + d.uses; }, 0); var sales = list.reduce(function (a, d) { return a + d.sales * u(d); }, 0); var given = list.reduce(function (a, d) { return a + d.given * u(d); }, 0);
    return { list: list, uses: uses, sales: sales, given: given, share: uses / Math.max(1, sim.orders30) * 100 }; };
  // The most a "money off" discount can give, in each currency, and the checks of the discount forms.
  D.DISC_MAX = { USD: 1000, JPY: 100000, AED: 4000 };
  D.wholeCheck = function (msg) { return function (v) { return Math.floor(Number(v)) === Number(v) ? '' : msg; }; };
  D.moneyCheck = function (cur) { var dec = D.CUR[cur].dec; return function (v) { var n = Number(v); var k = Math.pow(10, dec); return Math.round(n * k) / k === n ? '' : (dec ? 'Two decimals at most.' : 'A whole amount, with no decimals.'); }; };
  D.discGives = function (d) { return d.kind === 'ship' ? 'Free delivery' : (d.kind === 'amount' ? D.fm(d.val, d.cur) + ' off' : d.val + '% off'); };
  D.discRules = function (d) { var r = []; if (d.min) { r.push('from ' + D.fm(d.min, d.cur)); } if (d.first) { r.push('first order only'); } if (d.group) { r.push('buyers tagged ' + d.group); } if (d.once) { r.push('once for each buyer'); } if (d.limit) { r.push(d.limit + ' uses in all'); } return r.length ? r.join(' · ') : 'no conditions'; };
  // When a discount runs, in words. from and to are days before today (a day ahead is below 0). An end is there unless noEnd is set; the sample discounts without noEnd use to -1 for no end.
  D.discEnds = function (d) { return d.noEnd === undefined ? d.to !== -1 : !d.noEnd; };
  D.discWhen = function (d) { var end = D.discEnds(d); return d.state === 'scheduled' ? 'starts ' + D.day(d.from * 1440) + (end ? ', ends ' + D.day(d.to * 1440) : ', no end') : (d.state === 'ended' ? 'ran ' + D.day(d.from * 1440) + ' to ' + D.day(d.to * 1440) : (d.state === 'draft' ? 'not started' : 'since ' + D.day(d.from * 1440) + (end ? ', until ' + D.day(d.to * 1440) : ', no end'))); };
  // The Starts and Ends fields of the discount forms: a day as 2026-12-20 to days before today (null when it is not a real day), and back.
  D.discDayOf = function (t) { var x = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(t || '').trim()); if (!x) { return null; } var d = new Date(+x[1], +x[2] - 1, +x[3]); if (d.getMonth() !== +x[2] - 1 || d.getDate() !== +x[3]) { return null; }
    var t0 = new Date(T0); return Math.round((new Date(t0.getFullYear(), t0.getMonth(), t0.getDate()) - d) / 86400000); };
  D.discDateOf = function (days) { var d = new Date(T0 - days * 86400000); return d.getFullYear() + '-' + p2(d.getMonth() + 1) + '-' + p2(d.getDate()); };
  // The checks of Starts and Ends. A day within ten years either way; the end is not before the start (start: days before today, or null when the form starts it now).
  D.discDayCheck = function (v) { var n = D.discDayOf(v); return n === null ? 'A day such as ' + D.discDateOf(-7) + ': year, month, day.' : (Math.abs(n) > 3650 ? 'A day within ten years of today.' : ''); };
  D.discEndCheck = function (v, start) { var e = D.discDayOf(v); var bad = D.discDayCheck(v); if (bad) { return bad; } return start !== null && start !== undefined && e > start ? 'The end cannot be before the start (' + D.day(start * 1440) + ').' : ''; };
  // The state that follows from the days: a start ahead waits, an end that passed has ended. A draft stays a draft and a paused discount stays paused until it ends.
  D.discStateAt = function (state, from, to, noEnd) { if (state === 'draft') { return 'draft'; } if (!noEnd && to > 0) { return 'ended'; } if (from < 0) { return 'scheduled'; } return state === 'paused' ? 'paused' : 'active'; };
  // The order flow: a list of steps, not a fixed five. Commerce ships five, a plugin adds its own between them
  // (the Warehouse plugin is the sample, on in Kiln & Co.), and each step can start workflows of Mishka Automation.
  D.FLOW_CORE = [['placed', 'Placed', 'cart'], ['paid', 'Paid', 'card'], ['packed', 'Packed', 'box'], ['shipped', 'Shipped', 'truck'], ['delivered', 'Delivered', 'home']];
  D.FLOW_AUTO = { placed: ['Thank the buyer by email'], paid: ['Tell the warehouse to pick', 'Add the buyer to the newsletter list, if they agreed'], picked: [], packed: ['Buy the label and print it'], shipped: ['Send the tracking link', 'Tell the team channel about a large order'], delivered: ['Ask for a review after 7 days'] };
  D.FLOW_WHEN = { placed: 'An order is placed', paid: 'The money arrives', picked: 'The warehouse picked the items', packed: 'The parcel is packed', shipped: 'The courier takes the parcel', delivered: 'The parcel is at the door' };
  D.flow = function (store, S) { var f = D.FLOW_CORE.map(function (x) { return { id: x[0], k: x[1], icon: x[2], by: 'Commerce', plug: '' }; });
    if (D.whOn(S, store)) { f.splice(2, 0, { id: 'picked', k: 'Picked', icon: 'list', by: 'the Warehouse plugin', plug: 'Warehouse' }); }
    f.forEach(function (s) { s.auto = D.FLOW_AUTO[s.id] || []; s.when = D.FLOW_WHEN[s.id]; }); return f; };
  D.flowDrawer = function (H, s, rows) { return H.drawer({ title: 'Step: ' + s.k, sub: 'Added by ' + s.by + '. ' + s.when + '.', icon: s.icon, tone: s.plug ? 'info' : 'mute', chips: [[s.plug ? 'Plugin step' : 'Core step', s.plug ? 'info' : 'mute'], [s.auto.length ? D.many(s.auto.length, 'workflow') : 'No workflow', s.auto.length ? 'ok' : 'mute']],
    sections: [].concat(rows ? [{ t: 'For this order', rows: rows }] : [], [
      s.auto.length ? { t: 'Mishka Automation starts here', list: s.auto.map(function (a, i) { return { t: a, n: 'Runs when: ' + s.when.toLowerCase(), r: 'on', tone: 'ok' }; }) } : { t: 'Mishka Automation starts here', note: 'No workflow starts at this step yet. Any workflow can: the step is a trigger in Mishka Automation.' },
      { t: 'Open to plugins', text: 'The steps of an order are a list. A plugin adds its own before or after any of them, such as picking in a warehouse, a quality check or a hand-over to a driver, and Commerce waits for it. What the step did is written to Activity of the CMS.' }]),
    actions: [{ label: 'Add a workflow on Order flow', kind: 'primary', file: 'Flow', sel: { step: s.id } }] }); };
  // One place for what a return does next, used by the list and by the board of one return.
  // Declining a return is final: the buyer gets the reason by email. One confirm with a reason that is needed, then a toast without Undo.
  D.retDeclineForm = function (H, id, who, then) { H.forms[id] = { title: 'Decline this return?', sub: who + ' gets an email with your reason. The order stays as it is. This cannot be taken back.', icon: 'undo', w: 520, submit: 'Decline',
    fields: [{ k: 'why', label: 'Reason, the buyer reads it', kind: 'area', req: true, len: 300, span: 2, ph: 'Such as: the 30 days are over' }], done: function (v) { then(String(v.why || '').trim()); } }; return H.form(id); };
  D.retDeclineText = function (who) { return 'Declined. ' + who + ' got your reason by email. A declined return cannot be taken back.'; };
  D.retSet = function (H, r, state, note) { var was = H.now().rt || {}; var rt = Object.assign({}, was); rt[r.id] = state; var p = { rt: rt }; var wasStock = { stk: H.now().stk, moves: H.now().moves };
    if (note && note.restock && r.line) { Object.assign(p, D.stockPatch(H, [[r.line.sku, r.info.qty]], 'Return', r.o.no + ', back on the shelf')); }
    if (note && note.made) { p.made = (H.now().made || []).concat([Object.assign({ born: H.T }, note.made)]); }
    var wasOrd = H.now().ord || {}; /* a refund of a return is a refund of its order: the order, the customer and the money pages read it from there */
    if (state === 'refunded' && r.o) { var amt = Math.min(Math.max(0, r.o.total - r.o.refunded), (note && note.amount) || r.amount || 0); if (amt > 0) { var ord = Object.assign({}, wasOrd); var w = ord[r.o.id] || {}; var tot = Math.round((r.o.refunded + amt) * 100) / 100; var full = tot >= r.o.total - 0.001;
      ord[r.o.id] = Object.assign({}, w, { refunded: tot, pay: full ? 'refunded' : 'partial', aCn: (w.aCn || []).concat([{ amt: amt, at: Date.now(), why: 'The items came back' }]), did: (w.did || []).concat([{ t: D.fm(amt, r.cur) + ' refunded', n: 'For the return of ' + (r.line ? D.lineName(r.line) : 'an item'), at: Date.now(), plug: '' }]) }); p.ord = ord; } }
    var was0 = H.now(); H.put(p); return D.undoOwn(H, was0); };
  // A replacement at no charge: same buyer, same lines, paid, so it lands in To pick or To pack of Fulfilment like any order.
  D.replacement = function (o, lines, why) { return { store: o.store, email: D.cust(o.cust).email, lines: lines.map(function (l) { return [l.sku, l.qty]; }), how: 'free', ship: 'ship', free: true, of: o.no, why: why || '' }; };
  D.retNext = function (r) { return { requested: ['Approve', 'check'], approved: ['It came back', 'box'], received: [r.info.wants === 'swap' ? 'Send another one' : 'Refund ' + D.fm(r.amount, r.cur), r.info.wants === 'swap' ? 'truck' : 'undo'] }[r.state] || null; };
  D.retDo = function (H, r, rules) { var who = r.cust ? r.cust.name : 'The buyer'; var item = r.line ? D.lineName(r.line) : 'the item';
    if (r.state === 'requested') { return function () { var undo = D.retSet(H, r, 'approved'); H.toast('Approved. ' + who + ' got the return label' + ((rules || {}).pays === 'buyer' ? ', the postage is on them.' : ', the postage is on the store.'), { tone: 'ok', undo: undo }); }; }
    if (r.state === 'approved') { return H.ask({ title: 'Did ' + item + ' come back?', text: (r.info.cat === 'damaged' || r.info.cat === 'faulty') ? 'It was sent back as ' + D.RCAT[r.info.cat].toLowerCase() + ', so it is not put back on the shelf. It is written off in Stock.' : 'It goes back on the shelf: ' + r.info.qty + ' more to sell.', ok: 'It came back', then: function () { var restock = !(r.info.cat === 'damaged' || r.info.cat === 'faulty') && (rules || {}).restock !== false; var undo = D.retSet(H, r, 'received', { restock: restock }); H.toast(item + ' is back' + (restock ? ' and on the shelf again.' : '. It is written off, not put on the shelf.'), { tone: 'ok', undo: undo }); } }); }
    if (r.state === 'received') { return r.info.wants === 'swap' ? H.ask({ title: 'Send another ' + item + '?', text: 'A new order is made for ' + who + ' at no charge, linked to ' + r.o.no + '. It waits in Fulfilment like any paid order.', ok: 'Send another one', then: function () { var undo = D.retSet(H, r, 'swapped', { made: D.replacement(r.o, [{ sku: r.line ? r.line.sku : r.o.lines[0].sku, qty: r.info.qty }], 'return') }); H.toast('A replacement for ' + who + ' is made at no charge. It is at the top of Orders and waits in Fulfilment.', { tone: 'ok', undo: undo, href: 'Fulfilment.dc.html', linkText: 'Open Fulfilment' }); } })
      : H.ask({ title: 'Refund ' + D.fm(r.amount, r.cur) + '?', text: 'The money goes back the way it was paid' + (r.info.wants === 'credit' ? ', or as store credit if you pick that on the order.' : '.') + ' A credit note is made and the buyer gets an email by the CMS mailer. This cannot be taken back.', ok: 'Refund', then: function () { D.retSet(H, r, 'refunded'); H.toast(D.fm(r.amount, r.cur) + ' is on its way back to ' + who + '. A refund cannot be taken back. A new charge is a new order.', { tone: 'ok' }); } }); }
    return function () {}; };
