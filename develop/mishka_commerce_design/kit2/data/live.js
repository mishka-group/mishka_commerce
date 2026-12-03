  // The live view (under Overview): everything that moves in the shop, in one picture.
  // Nothing here is a number of its own: the events are read from the same orders, stock, carts, flow steps and plugins as the other boards,
  // so an order made on another board, a plugin that is switched off or a step that a store added shows here at once.
  var lvR = function (seed, i) { var x = Math.sin((seed + 1) * 12.9898 + (i + 1) * 78.233) * 43758.5453; return x - Math.floor(x); };
  var lvMod = function (n, m) { return m ? ((n % m) + m) % m : 0; };
  var lvGone = function (o) { return o.pay === 'failed' || o.pay === 'canceled'; };
  D.LIVE_WIN = 600; // the stream looks back ten minutes
  D.LIVE_KIND = { order: ['Order', '#eeedfb', '#4f4bcc', 'receipt'], money: ['Money', '#e9f6ef', '#177a53', 'coin'], stock: ['Stock', '#fdf3dc', '#8a5a00', 'box'], parcel: ['Parcel', '#eef1fb', '#3d55b8', 'truck'],
    cart: ['Cart', '#f2f1ec', '#3a382f', 'cart'], shop: ['Visitor', '#f6f0fb', '#7a3fa6', 'eye'], mail: ['Email', '#eaf5f8', '#1f6f86', 'mail'], plugin: ['Plugin', '#f2f1fc', '#5b57d6', 'puzzle'] };
  // The provider a way to pay goes through. Cash and a replacement at no charge go through none.
  D.LIVE_PROV = { card: 'stripe', apple: 'stripe', konbini: 'stripe', paypal: 'paypal', cod: 'cod', bank: 'bank' };
  // Refunded in full before anything was sent: the order ended, nothing ships.
  D.liveBack = function (o) { return o.pay === 'refunded' && ['shipped', 'part', 'delivered', 'returned'].indexOf(o.ful) < 0; };
  // The step of the store's flow an order has reached ('' when it never became an order to ship).
  D.liveStep = function (o, S) {
    if (lvGone(o) || D.liveBack(o)) { return ''; }
    if (o.pay === 'pending') { return 'placed'; }
    if (o.ful === 'delivered' || o.ful === 'returned') { return 'delivered'; }
    if (o.ful === 'shipped' || o.ful === 'part') { return 'shipped'; }
    if (o.ful === 'packed') { return 'packed'; }
    if (o.ful === 'new' && D.whOn(S, o.store) && D.lanes([o], S).pack.length) { return 'picked'; }
    return 'paid';
  };
  // People on the shop now. A sample that follows the visits of the store (orders of 30 days and its buy rate) and breathes with the clock.
  D.liveVis = function (sim, S, T, dh) {
    var tot = D.shopNow(sim, S, T, dh); var out = { now: tot.now, cart: tot.carts, open: tot.open, chk: tot.chk, hour: tot.hour, saw: 0, chan: {}, per: {} };
    // The totals are those of D.shopNow. A store's part follows its own visits (orders of 30 days and its buy rate); its open carts are counted.
    var w = {}; var ws = 0; sim.ids.forEach(function (id) { var v = sim.per[id]; var d = D.DASH[id]; w[id] = v.orders30 / (d.conv / 100) * (1 + 0.06 * Math.sin(T / 13 + d.seed)); ws += w[id]; });
    var share = function (total, key) { var left = total; sim.ids.forEach(function (id, i) { var n = i === sim.ids.length - 1 ? left : Math.min(left, Math.round(total * w[id] / (ws || 1))); out.per[id][key] = n; left -= n; }); };
    sim.ids.forEach(function (id) { out.per[id] = { cart: tot.open.filter(function (c) { return c.store === id; }).length }; });
    share(tot.now, 'now'); share(tot.chk, 'chk'); share(tot.hour, 'hour');
    sim.ids.forEach(function (id) { var d = D.DASH[id]; var p = out.per[id]; p.saw = Math.min(p.now, Math.max(p.now ? 1 : 0, Math.round(p.now * d.saw / 100))); out.saw += p.saw; d.chan.forEach(function (c) { out.chan[c[0]] = (out.chan[c[0]] || 0) + p.hour * c[1] / 100; }); });
    out.chans = Object.keys(D.CHAN).map(function (k) { return { id: k, name: D.CHAN[k][0], icon: D.CHAN[k][1], hour: Math.round(out.chan[k] || 0) }; }).sort(function (a, b) { return b.hour - a.hour; });
    var gap = out.hour - out.chans.reduce(function (a, c) { return a + c.hour; }, 0); if (out.chans.length) { out.chans[0].hour = Math.max(0, out.chans[0].hour + gap); } /* rounding: the boxes add up to the tile */
    var left = out.now; out.chans.forEach(function (c, i) { c.now = i === out.chans.length - 1 ? Math.max(0, left) : Math.min(left, Math.round(out.now * c.hour / Math.max(1, out.hour))); left -= c.now; });
    return out;
  };
  // Everything one order did by itself in its first seconds, and the scans of its parcel. at: seconds on the shared clock (below zero: before you opened the admin).
  var lvOrder = function (o, S, sim) {
    var at = -o.at * 60; var sid = o.store; var cur = o.cur; var c = D.cust(o.cust); var l = o.lines[0]; var out = []; var pay = o.pay0 || o.pay; var failed = pay === 'failed';
    var add = function (dt, kind, text, box, x) { out.push(Object.assign({ at: at + dt, kind: kind, text: text, store: sid, box: box, order: o.id, file: 'Order', sel: { order: o.id } }, x || {})); };
    var amt = D.fm(o.total, cur); var prov = D.LIVE_PROV[o.method] || ''; var pname = prov ? D.PROV[prov].name : '';
    add(0, 'order', 'New order ' + o.no + ' from ' + c.name + ': ' + D.itemsText(o) + (o.lines.length > 1 ? ' and ' + D.many(o.lines.length - 1, 'more line') : ''), 'placed', { amt: amt, good: true, first: true });
    if (failed) { add(2, 'money', 'The card was refused for ' + o.no + '. The buyer was asked to try another way to pay', prov || 'placed', { amt: amt, warn: true }); return out; }
    if (o.method === 'free') { add(2, 'money', o.no + ' is a replacement at no charge' + (o.replaces ? ' for ' + o.replaces : ''), 'placed', { amt: amt }); }
    else if (o.method === 'cash') { add(2, 'money', o.no + ' was paid in cash at the counter', 'placed', { amt: amt }); }
    else if (pay === 'cod') { add(2, 'money', o.no + ' will be paid at the door, cash on delivery', prov, { amt: amt }); }
    else if (pay === 'pending') { add(2, 'money', o.no + ' waits for ' + (o.method === 'bank' ? 'a bank transfer' : 'the payment, ' + (D.METHOD[o.method] || 'Card')) + '. Nothing ships before the money arrives', prov || 'placed', { amt: amt, warn: true }); }
    else { add(2, 'money', (D.METHOD[o.method] || 'Card') + ' payment arrived for ' + o.no + (pname ? ' through ' + pname : ''), prov || 'placed', { amt: amt }); }
    var k = sim.stockOf(l.sku); var name = l.name + (l.label !== 'One size' && l.label !== 'One set' ? ', ' + l.label : '');
    add(3, 'stock', name + ': ' + D.many(l.qty, 'piece') + ' held for ' + o.no + (k.state === 'out' ? '. None left to sell' : (k.state === 'low' ? '. Only ' + k.avail + ' left to sell' : ', ' + k.avail + ' left to sell')), 'stock', { warn: k.state !== 'ok', file: 'Product', sel: { product: l.prod } });
    add(5, 'mail', 'Order confirmation sent to ' + c.email, 'mails', {});
    if (D.plugOn(S, sid, 'automation')) { var flow = D.flowNow(S, sid); var wf = [];
      flow.forEach(function (f) { if (f.id === 'placed' || (f.id === 'paid' && pay !== 'pending')) { f.auto.forEach(function (a) { if (a.on) { wf.push(a.t); } }); } });
      if (wf.length) { add(8, 'plugin', 'Mishka Automation ran "' + wf[0] + '" for ' + o.no + (wf.length > 1 ? ' and ' + D.many(wf.length - 1, 'more workflow') : ''), 'auto', { file: 'Flow', sel: {}, plug: 'automation' }); } }
    if (D.whOn(S, sid) && pay !== 'pending' && !(o.ful0 === 'delivered' && o.isLive)) { add(12, 'plugin', 'Warehouse put ' + o.no + ' on the pick list: ' + D.many(o.items, 'piece'), 'picked', { file: 'Fulfilment', sel: {}, plug: 'warehouse' }); }
    // What somebody did to the order on a board (refund, marked as paid, packed, label, hold): every board writes it to the order with its time.
    var t0 = S && S.t0; (t0 ? (o.did || []) : []).forEach(function (d) { var pl = d.plug ? D.PLUGS.filter(function (p) { return p.name === d.plug; })[0] : null; if (pl && !D.plugOn(S, sid, pl.id)) { return; }
      var txt = String(d.t || ''); var money = /refund|paid|payment|money/i.test(txt); var road = /label|courier|shipped|handed|deliver|parcel/i.test(txt); var stop = /hold|cancel|dispute/i.test(txt);
      out.push({ at: (d.at - t0) / 1000, kind: pl ? 'plugin' : (money ? 'money' : (road ? 'parcel' : 'order')), text: (txt.indexOf(o.no) >= 0 ? txt : o.no + ': ' + txt) + (d.n ? '. ' + String(d.n).replace(/[.]$/, '') : ''), store: sid,
        box: money ? (prov || 'placed') : (road ? 'couriers' : (D.liveStep(o, S) || 'placed')), order: o.id, file: 'Order', sel: { order: o.id }, warn: stop || /refund/i.test(txt), byHand: true, plug: pl ? pl.id : '' }); });
    return out;
  };
  // The stream: what happened in the stores of the view in the last D.LIVE_WIN seconds, newest first.
  // o.order: only the story of one order, however old (for the board's "one order, step by step").
  D.liveEvents = function (sim, S, T, o) {
    o = o || {}; var W = D.LIVE_WIN; var ev = [];
    if (o.order) { var one = D.order(o.order, sim); if (!one || one.id !== o.order) { return []; }
      ev = lvOrder(one, S, sim).filter(function (e) { return e.at <= T; });
      if (one.ful === 'shipped' || one.ful === 'part' || one.ful === 'delivered') { var c1 = D.cust(one.cust); var a0 = -one.at * 60;
        var sent = a0 + Math.min((T - a0) * 0.55, 20 * 3600);
        ev.push({ at: sent, kind: 'parcel', text: D.carrier(one) + ' took the parcel of ' + one.no + ' at the door of the store', store: one.store, box: 'couriers', order: one.id });
        ev.push({ at: sent + 4, kind: 'mail', text: 'Tracking link sent to ' + c1.email, store: one.store, box: 'mails', order: one.id });
        if (one.ful === 'delivered') { ev.push({ at: a0 + (T - a0) * 0.9, kind: 'parcel', text: 'Delivered in ' + c1.city + ': ' + one.no, store: one.store, box: 'delivered', order: one.id, good: true }); } }
      ev.forEach(function (e) { e.ago = T - e.at; }); return ev.sort(function (a, b) { return a.at - b.at; }); }
    var push = function (e) { if (e.at <= T && e.at > T - W) { e.ago = T - e.at; ev.push(e); } };
    sim.ids.forEach(function (sid) { var v = sim.per[sid]; var seed = D.DASH[sid].seed; var cur = v.cur; var prods = v.prods.filter(function (p) { return p.status === 'live'; });
      v.rows.forEach(function (r) { if (-r.at * 60 > T - W - 30 || (r.did && r.did.length)) { lvOrder(r, S, sim).forEach(push); } }); // an old order comes back into the stream when somebody changes it
      var rep = function (every, off, fn) { for (var t0 = Math.floor(T / every) * every + off; t0 > T - W; t0 -= every) { if (t0 <= T) { var e = fn(t0, Math.floor(t0 / every)); if (e) { e.at = t0; e.store = sid; push(e); } } } };
      var prodAt = function (n) { return prods[lvMod(n * 7 + seed, prods.length)]; };
      if (prods.length) {
        rep(53 + seed % 7, 9, function (t0, n) { var p = prodAt(n); var pv = p.variants[lvMod(n, p.variants.length)]; var kind = lvMod(n, 3);
          return kind === 0 ? { kind: 'cart', text: 'A visitor put ' + p.name + ' in the cart', box: 'cart', amt: D.fm(pv.price, cur), file: 'Product', sel: { product: p.id } }
            : { kind: 'cart', text: kind === 1 ? 'A cart reached the shipping step of the checkout' : 'A cart reached the payment step of the checkout', box: 'chk', amt: D.fm(rc(pv.price * (1 + lvMod(n, 2)), cur), cur), file: 'Carts', sel: {} }; });
        rep(29 + seed % 5, 4, function (t0, n) { var p = prodAt(n + 3); var kind = lvMod(n, 7); var f = D.DASH[sid].find[lvMod(Math.floor(n / 7), D.DASH[sid].find.length)];
          if (kind === 0) { return { kind: 'shop', text: 'Somebody searched the shop for "' + f[0] + '"' + (f[2] === 0 ? ' and found nothing' : ' and got ' + D.many(f[2], 'product')), box: 'look', warn: f[2] === 0, file: 'Main', sel: {} }; }
          var from = [0, ['blog', 'A reader of the blog opened '], ['social', 'Came from Instagram and opened '], ['search', 'Came from a search engine and opened '], ['direct', 'Typed the address of the shop and opened '], ['mail', 'Came from the newsletter and opened '], ['ref', 'Came from another site and opened ']][kind];
          return { kind: 'shop', text: from[1] + p.name, box: 'chan:' + from[0], file: 'Product', sel: { product: p.id } }; });
      }
      var way = v.rows.filter(function (r) { return r.ful === 'shipped' || r.ful === 'part'; });
      if (way.length) { rep(83 + seed % 11, 20, function (t0, n) { var r = way[lvMod(n, way.length)]; var c = D.cust(r.cust);
        return { kind: 'parcel', text: 'Parcel of ' + r.no + ' scanned by ' + D.carrier(r) + ', on its way to ' + c.city, box: 'couriers', order: r.id, file: 'Order', sel: { order: r.id } }; }); }
      var done = v.rows.filter(function (r) { return r.ful === 'delivered'; });
      if (done.length && D.plugOn(S, sid, 'reviews')) { rep(131 + seed % 13, 61, function (t0, n) { var r = done[lvMod(n, done.length)]; var c = D.cust(r.cust); var stars = 5 - (lvMod(n, 5) === 3 ? 2 : (lvMod(n, 3) === 1 ? 1 : 0));
        return { kind: 'plugin', text: 'Product reviews: ' + c.name.split(' ')[0] + ' gave ' + r.lines[0].name + ' ' + D.many(stars, 'star'), box: 'look', warn: stars < 4, plug: 'reviews', file: 'Product', sel: { product: r.lines[0].prod } }; }); }
    });
    return ev.sort(function (a, b) { return b.at - a.at; });
  };
  // One order against the steps of its store: what is done, what it waits for, and the time it has left before the target of the next step.
  D.liveTrace = function (sim, S, T, oid) {
    var o = D.order(oid, sim); if (!o || o.id !== oid) { return null; }
    var flow = D.flowNow(S, o.store); var reached = D.liveStep(o, S); var ri = -1; flow.forEach(function (f, i) { if (f.id === reached) { ri = i; } });
    var c = D.cust(o.cust); var back = D.liveBack(o); var gone = lvGone(o) || back; var hold = o.ful === 'hold'; var mins = Math.max(0, o.ago); var budget = 0; var next = null;
    var rows = flow.map(function (f, i) { if (i <= ri + 1) { budget += f.hrs; } var st = gone ? 'off' : (i <= ri ? 'done' : (i === ri + 1 ? 'now' : 'todo')); if (st === 'now') { next = f; }
      return { id: f.id, k: f.k, icon: f.icon, st: st, plug: f.plug, own: f.own, who: f.who, hrs: f.hrs, auto: f.autoOn }; });
    var doneAll = !gone && ri === flow.length - 1; var hrs = mins / 60; var pct = next && budget ? hrs / budget : 0;
    var span = function (h) { return h < 1 ? Math.max(1, Math.round(h * 60)) + ' min' : (h < 48 ? (Math.round(h * 10) / 10) + ' h' : Math.round(h / 24) + ' days'); };
    return { o: o, no: o.no, name: c.name, place: D.place(c), total: D.fm(o.total, o.cur), store: D.store(o.store).name, rows: rows, gone: gone, back: back, hold: hold, placed: mins < 1 ? Math.max(1, Math.round(mins * 60)) + ' s ago' : D.ago(mins), doneAll: doneAll, next: next, reached: reached,
      late: !!next && pct > 1, pct: Math.min(1, pct), left: next ? Math.max(0, budget - hrs) : 0, budget: budget, budgetText: span(budget), age: span(hrs), leftText: next ? span(Math.max(0, budget - hrs)) : '', overText: next && pct > 1 ? span(hrs - budget) : '',
      method: D.METHOD[o.method] || 'Card', ship: o.shipName, items: D.many(o.items, 'item') };
  };
  // Sales of the last half hour, minute by minute (0 is the minute that runs now), in the money of the view.
  D.liveMinutes = function (sim, n) {
    var bars = []; for (var i = 0; i < n; i++) { bars.push({ v: 0, n: 0 }); }
    sim.orders.forEach(function (o) { var m = Math.floor(o.ago); if (m >= 0 && m < n && !lvGone(o) && o.pay !== 'pending') { bars[m].v += o.total * D.usdOf(sim, o.cur); bars[m].n += 1; } });
    return { bars: bars.reverse(), total: bars.reduce(function (a, b) { return a + b.v; }, 0), n: bars.reduce(function (a, b) { return a + b.n; }, 0) };
  };
  // What left the shelf in the last hour: one line a variant, with what is left to sell now.
  D.liveStock = function (sim, mins) {
    var by = {}; var list = [];
    sim.orders.forEach(function (o) { if (o.ago < mins && !lvGone(o)) { o.lines.forEach(function (l) { if (!by[l.sku]) { by[l.sku] = { sku: l.sku, prod: l.prod, name: l.name, label: l.label, sw: l.sw, icon: l.icon, store: o.store, qty: 0, last: o.ago }; list.push(by[l.sku]); } by[l.sku].qty += l.qty; by[l.sku].last = Math.min(by[l.sku].last, o.ago); }); } });
    list.forEach(function (x) { var k = sim.stockOf(x.sku); x.left = k.avail; x.state = k.state; x.lowAt = k.lowAt; });
    return list.sort(function (a, b) { return a.last - b.last; });
  };
  // The products people look at now. The people on the shop are shared out over the live products; a product that just sold draws more eyes.
  D.liveLook = function (sim, T, vis) {
    var out = [];
    sim.ids.forEach(function (id) { var v = sim.per[id]; var seed = D.DASH[id].seed; var prods = v.prods.filter(function (p) { return p.status === 'live'; }); if (!prods.length) { return; }
      var hot = {}; v.rows.forEach(function (o) { if (o.ago < 30) { o.lines.forEach(function (l) { hot[l.prod] = 1; }); } });
      var w = prods.map(function (p, i) { return 0.25 + lvR(seed, i) + (hot[p.id] ? 0.6 : 0) + 0.3 * Math.sin(T / 17 + i * 1.9); }); var ws = w.reduce(function (a, b) { return a + Math.max(0.05, b); }, 0);
      var pool = vis.per[id].saw; var carts = vis.per[id].cart; var views = vis.per[id].hour * D.DASH[id].saw / 100 * 2.1;
      prods.forEach(function (p, i) { var share = Math.max(0.05, w[i]) / ws; var worst = 'ok'; var left = 0; p.variants.forEach(function (x) { var k = v.stock[x.sku]; if (k) { left += k.avail; if (k.state === 'out' || (k.state === 'low' && worst === 'ok')) { worst = k.state; } } });
        out.push({ prod: p.id, name: p.name, icon: p.icon, sw: p.variants[0].sw, store: id, eyes: Math.round(pool * share), views: Math.max(1, Math.round(views * share)), carts: Math.round(carts * share), share: share, left: left, state: left === 0 ? 'out' : worst, price: p.variants[0].price, cur: v.cur }); }); });
    return out.sort(function (a, b) { return b.views - a.views || b.share - a.share; });
  };
