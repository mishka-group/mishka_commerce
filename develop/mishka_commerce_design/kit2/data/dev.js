  // Extend, the parts only Modules, Module and Developers show: the health, the settings and the price of a plugin, API keys, webhooks, deliveries.
  // Sample numbers. What an admin changes lives in the shared store:
  //   plugAsk [{id, src, ver}] (a package added by its Hex name or Git address, compiled at the next restart),
  //   devKeys {store: [[id, name, tail, scopes, by, ends]]}, devKeyGone {'store:id': true}, devHooks {store: [[id, address, events]]}, devHookOn {'store:id': true or false}, devHookGone {'store:id': true}.

  // Health of a plugin: runs for each order of a store, errors in 10,000 runs, average time of one run in ms, time it adds to the checkout in ms.
  D.PLUG_HEALTH = { pay: [2.4, 6, 212, 46], automation: [3.1, 11, 38, 0], labels: [1.6, 23, 164, 14], warehouse: [1.2, 2, 21, 0], reviews: [0.9, 31, 44, 0], gifts: [1.1, 0, 12, 9], migration: [0.02, 0, 1900, 0],
    giftcards: [0.3, 4, 58, 14], digital: [0.4, 7, 72, 0], subs: [0.5, 9, 96, 11], loyalty: [1.3, 12, 31, 22], sms: [1.8, 40, 240, 0], liverates: [1.1, 55, 640, 310], books: [0.1, 3, 420, 0], sap: [2.2, 18, 380, 0], dsd: [0.7, 10, 150, 0] };
  // sid null: every store it is on in. A plugin that came from the library a moment ago has no past yet.
  D.plugHealth = function (sim, S, id, sid) { var h = D.PLUG_HEALTH[id] || [1, 5, 40, 0]; var p = D.plugsNow(S).filter(function (x) { return x.id === id; })[0];
    var ids = p && p.here ? p.stores.filter(function (x) { return !sid || x === sid; }) : []; var fresh = !p || p.lib;
    // Counted store by store and added up, so All stores is always the sum of the stores. No run means no time: ms and co are 0 then (ms0 is the time it is known for).
    var per = fresh ? [] : ids.map(function (x) { var r = Math.round(sim.per[x].orders30 * h[0]); return [r, Math.round(r * h[1] / 10000)]; });
    var runs = per.reduce(function (a, x) { return a + x[0]; }, 0); var errs = per.reduce(function (a, x) { return a + x[1]; }, 0);
    return { runs: runs, errs: errs, rate: runs ? errs / runs * 100 : 0, ms: runs ? h[2] : 0, ms0: h[2], co: runs ? h[3] : 0, co0: h[3], fresh: fresh, on: ids.length > 0 }; };
  // Where a plugin comes from: its package name on Hex.
  D.PLUG_PKG = { pay: 'mishka_pay', automation: 'mishka_automation', labels: 'mishka_parcel_labels', warehouse: 'mishka_warehouse', reviews: 'northwind_reviews', gifts: 'paper_crane_gift_notes', migration: 'mishka_cms_migration', giftcards: 'mishka_gift_cards', digital: 'mishka_digital_goods',
    subs: 'mishka_subscriptions', loyalty: 'northwind_loyalty', sms: 'relay_notices', liverates: 'relay_live_rates', books: 'ledgerline_export', sap: 'mishka_sap', dsd: 'mishka_dsd' };
  // What a paid plugin costs, in USD a month for the whole install. Sample prices, set by the maker of the plugin.
  D.PLUG_PRICE = { loyalty: 12, sms: 9, liverates: 15, books: 19 };
  D.plugPrice = function (p) { return p.price === 'Paid' ? D.fm(D.PLUG_PRICE[p.id] || 10, 'USD') + ' a month' : (p.price === 'Enterprise' ? 'By agreement' : 'Free'); };
  // The settings of a plugin, kept for each store under 'plug:<id>:<key>'. A switch: [key, 'tog', title, note, on by default]. A number: [key, 'num', title, note, default, smallest, largest, unit].
  D.PLUG_SETS = {
    pay: [['retry', 'tog', 'Read a notice of the provider again when it fails', 'Up to 5 times in 24 hours. After that the team is told.', true], ['nightly', 'tog', 'Check the keys of every provider each night', 'A key that stopped working shows on Payments before a buyer finds out.', true], ['log', 'num', 'Keep the payment log for', 'After that only the totals stay.', 90, 30, 365, 'day']],
    automation: [['testRuns', 'tog', 'Run workflows for test orders too', 'Off keeps test orders out of emails and chat.', false], ['tell', 'tog', 'Tell the team when a workflow fails', 'In the notification centre of the CMS.', true], ['perHour', 'num', 'Workflow runs in one hour, at most', 'A guard against a workflow that starts itself again.', 600, 50, 5000, 'run']],
    labels: [['auto', 'tog', 'Buy the label when an order is packed', 'Off: the packer presses "Buy label" for each parcel.', true], ['stops', 'tog', 'Email the buyer at every stop of the parcel', 'Off sends only "on its way" and "delivered".', false], ['back', 'tog', 'Put a return label in every parcel', 'It is paid for only when the buyer uses it.', false], ['quiet', 'num', 'Ask the courier again when a parcel is quiet for', 'A parcel with no news gets a second look.', 48, 6, 168, 'hour']],
    warehouse: [['scan', 'tog', 'Scan the barcode at the shelf', 'A wrong item cannot be picked.', true], ['walk', 'tog', 'Pick several orders in one walk', 'The pick list is sorted by shelf, not by order.', true], ['batch', 'num', 'Orders in one walk, at most', 'More orders, fewer walks, a heavier cart.', 12, 1, 60, 'order']],
    reviews: [['read', 'tog', 'Read a review before it shows', 'Off: a review shows at once and you can hide it later.', true], ['real', 'tog', 'Mark a review that comes from an order', 'Buyers trust "bought here" more than a bare star.', true], ['wait', 'num', 'Ask for a review after', 'Counted from the day the parcel arrived.', 7, 1, 60, 'day'], ['short', 'num', 'Shortest review', 'A review under this length is asked for a few more words.', 20, 0, 200, 'character']],
    gifts: [['noPrice', 'tog', 'Print the slip without prices', 'For every order that carries a note.', true], ['wrap', 'tog', 'Offer gift wrap at the checkout', 'A tick box under the note.', false], ['len', 'num', 'Longest note', 'It has to fit on the slip.', 240, 40, 600, 'character']],
    migration: [['photos', 'tog', 'Bring the photos over', 'They go into the storage of the CMS.', true], ['redirect', 'tog', 'Keep the old addresses working', 'Each old product address leads to its new page.', true], ['batch', 'num', 'Records in one batch', 'Smaller is slower and lighter on the old shop.', 200, 20, 1000, 'record']],
    giftcards: [['part', 'tog', 'A card can pay a part of an order', 'The rest is paid with another way to pay.', true], ['send', 'tog', 'Email the card to the person it is for', 'On the day the buyer picks.', true], ['life', 'num', 'A card is good for', 'Check what the law of your country allows.', 24, 6, 120, 'month']],
    digital: [['paidOnly', 'tog', 'Open the link only when the money arrived', 'A bank transfer waits until it shows in the bank.', true], ['stamp', 'tog', 'Stamp a PDF with the name of the buyer', 'A shared file can be traced.', false], ['tries', 'num', 'Downloads for one order, at most', 'A buyer can ask for more.', 5, 1, 50, 'download'], ['days', 'num', 'The link works for', 'After that the buyer signs in to get a new one.', 30, 1, 365, 'day']],
    subs: [['pause', 'tog', 'A buyer can pause a subscription', 'From their account, for up to 3 months.', true], ['again', 'tog', 'Try a failed renewal again', 'After 1, 3 and 7 days, with an email each time.', true], ['warn', 'num', 'Tell the buyer before a renewal', 'So no charge is a surprise.', 3, 1, 14, 'day']],
    loyalty: [['show', 'tog', 'Show the points at the checkout', 'The buyer sees what this order earns.', true], ['birthday', 'tog', 'Double points on a birthday', 'Only for buyers who gave the date.', false], ['back', 'num', 'Share of an order that comes back as points', 'Counted on the price of the items, not on delivery.', 5, 1, 30, 'percent'], ['lost', 'num', 'Points are lost after', 'The buyer gets an email a month before.', 12, 3, 60, 'month']],
    sms: [['night', 'tog', 'No message at night', 'Between 21:00 and 08:00, in the time of the buyer.', true], ['yes', 'tog', 'Ask for a yes at the checkout', 'No message goes out without it.', true], ['len', 'num', 'Longest message', 'A longer one is cut at the last full sentence.', 160, 70, 480, 'character']],
    liverates: [['fallback', 'tog', 'Use the rates of the store when the courier is slow', 'The buyer never waits at an empty list.', true], ['keep', 'tog', 'Remember a price for the same cart', 'For 10 minutes.', true], ['wait', 'num', 'Wait for the courier, at most', 'Then the rates of the store are shown.', 3, 1, 10, 'second'], ['add', 'num', 'Add to the price of the courier', 'For the box and the packing.', 0, 0, 50, 'percent']],
    books: [['daily', 'tog', 'Post once a day, not for each payout', 'One line a day is easier to read.', true], ['refunds', 'tog', 'Post a refund as its own line', 'Off: it is taken off the sales of the day.', true], ['lock', 'num', 'Leave books alone that are older than', 'A closed month stays closed.', 30, 1, 365, 'day']],
    sap: [['both', 'tog', 'Stock goes both ways', 'A sale here lowers the stock in SAP, a delivery there raises it here.', true], ['prices', 'tog', 'Prices come from SAP', 'A price changed here is written over at the next run.', true], ['every', 'num', 'Bring changes over every', 'A shorter time is more load on SAP.', 15, 5, 720, 'minute']],
    dsd: [['sign', 'tog', 'Ask for a signature at the hand over', 'On the phone of the driver.', true], ['cash', 'tog', 'A driver can take cash', 'Settled at the end of the day.', true], ['stops', 'num', 'Stops on one route, at most', 'More stops are split over two vans.', 40, 5, 200, 'stop']] };
  D.plugSets = function (S, sid, id) { return (D.PLUG_SETS[id] || []).map(function (x) { var key = 'plug:' + id + ':' + x[0]; return { key: key, kind: x[1], t: x[2], n: x[3], d: x[4], val: D.cfg(S, sid, key, x[4]), min: x[5], max: x[6], unit: x[7] || '' }; }); };
  // A package a master added by its Hex name or its Git address. It runs after the next restart of the CMS.
  D.plugAsks = function (S) { return ((S && S.plugAsk) || []).map(function (x) { return { id: x.id, src: x.src, ver: x.ver || 'newest', git: /^https:/.test(x.src) }; }); };

  // Developers. What a key may do.
  D.DEV_SCOPES = [['orders:read', 'Read orders'], ['orders:write', 'Change orders'], ['products:read', 'Read products'], ['products:write', 'Change products'], ['stock:write', 'Change stock'], ['customers:read', 'Read buyers'], ['payouts:read', 'Read payouts'], ['webhooks:write', 'Manage webhooks']];
  // id, name, the last four signs, scopes, who made it, minutes since it was last used (-1: not in 30 days), its share of the calls of the store, days since it was made, days until it ends (0: it does not end)
  D.DEV_KEYS = {
    kiln: [['k1', 'Storefront app', '3f9a', ['orders:read', 'products:read', 'customers:read'], 'Maya Ortiz', 2, 0.62, 212, 0], ['k2', 'Till of the studio shop', 'c07d', ['orders:write', 'stock:write', 'products:read'], 'Maya Ortiz', 14, 0.27, 148, 0],
      ['k3', 'Books, every night', '81be', ['orders:read', 'payouts:read'], 'master@example.com', 760, 0.11, 96, 269], ['k4', 'Old agency script', '5a22', ['orders:write', 'products:write', 'customers:read'], 'master@example.com', -1, 0, 540, 0]],
    matcha: [['k1', 'Tea club app', '77d1', ['orders:read', 'products:read', 'customers:read'], 'master@example.com', 9, 0.81, 64, 0], ['k2', 'Stock sheet', 'e4c0', ['stock:write', 'products:read'], 'master@example.com', 190, 0.19, 30, 60]],
    dar: [['k1', 'Cafe ordering app', 'b2f6', ['orders:write', 'products:read', 'customers:read'], 'Salim Haddad', 4, 0.55, 301, 0], ['k2', 'Roastery screen', '09ac', ['orders:read'], 'Salim Haddad', 1, 0.31, 120, 0], ['k3', 'Books, every night', 'd3e8', ['orders:read', 'payouts:read'], 'master@example.com', 610, 0.14, 88, 277]] };
  // The calls of the keys add up to the calls of the store (D.USE), which Plan and usage shows too.
  D.devKeysNow = function (S, sid) { S = S || {}; var gone = S.devKeyGone || {}; var api = D.USE[sid].api; var base = D.DEV_KEYS[sid] || []; var rest = api;
    var calls = base.map(function (k, i) { var n = i === 0 ? 0 : Math.round(api * k[6]); rest -= n; return n; }); if (calls.length) { calls[0] = rest; }
    var old = base.map(function (k, i) { return { id: k[0], name: k[1], tail: k[2], scopes: k[3], by: k[4], last: k[5], calls: calls[i], made: k[7], ends: k[8], fresh: false }; });
    var add = ((S.devKeys || {})[sid] || []).map(function (k) { return { id: k[0], name: k[1], tail: k[2], scopes: k[3], by: k[4], last: -1, calls: 0, made: 0, ends: k[5] || 0, fresh: true }; });
    return old.concat(add).filter(function (k) { return !gone[sid + ':' + k.id]; }).map(function (k) { return Object.assign(k, { mask: 'mc_' + sid + '_••••••••' + k.tail, stale: !k.fresh && k.last < 0 }); }); };
  D.scopeText = function (id) { var x = D.DEV_SCOPES.filter(function (s) { return s[0] === id; })[0]; return x ? x[1] : id; };
  // A sample key, shown once when it is made. It is not a real secret: the word "sample" is part of it.
  D.devKeyMake = function (sid, name, n) { var h = 7; String(name + ':' + sid + ':' + n).split('').forEach(function (c) { h = (h * 33 + c.charCodeAt(0)) % 2147483647; }); var hex = ('0000000' + h.toString(16)).slice(-8); var tail = hex.slice(-4);
    return { tail: tail, full: 'mc_' + sid + '_sample_' + hex + hex.split('').reverse().join('').slice(0, 4) + tail }; };
  // Webhooks: id, address ({host} is the address of the store), events, on, share of the deliveries that arrived in 30 days, average answer in ms.
  D.DEV_HOOKS = {
    kiln: [['h1', 'https://ops.{host}/hooks/commerce', ['order.paid', 'order.shipped', 'order.delivered', 'refund.created'], true, 99.7, 84], ['h2', 'https://chat.example.org/notify/orders', ['order.placed', 'order.paid', 'stock.low'], true, 98.2, 131], ['h3', 'https://old-crm.example.net/hook', ['order.paid', 'order.cancelled', 'customer.created'], true, 71.4, 2300]],
    matcha: [['h1', 'https://ops.{host}/hooks/commerce', ['order.paid', 'order.shipped'], true, 99.9, 61]],
    dar: [['h1', 'https://ops.{host}/hooks/commerce', ['order.placed', 'order.paid', 'order.shipped', 'order.delivered'], true, 99.4, 96], ['h2', 'https://roastery.example.com/queue', ['order.paid'], true, 96.8, 210]] };
  // A test sent with "Send a test" is a delivery too: devTests {store: [[id, hook id, event, answer code, ms]]}, the newest last. It needs no Undo.
  D.devTestsOf = function (S, sid) { return (((S || {}).devTests || {})[sid] || []).map(function (t, i) { return { id: t[0], hook: t[1], ev: t[2], code: t[3], ms: t[4], at: i }; }); };
  // keepGone: the webhooks that were removed stay in the list with gone: true, because what they got is history (Deliveries reads them).
  D.devHooksNow = function (S, sid, v, keepGone) { S = S || {}; var s = D.store(sid); var on = S.devHookOn || {}; var gone = S.devHookGone || {}; var n30 = v ? v.orders30 : 0; var tests = D.devTestsOf(S, sid);
    var old = (D.DEV_HOOKS[sid] || []).map(function (h) { return { id: h[0], url: h[1].replace('{host}', s.host), events: h[2], on0: h[3], ok0: h[4], ms: h[5], fresh: false }; });
    var add = ((S.devHooks || {})[sid] || []).map(function (h) { return { id: h[0], url: h[1], events: h[2], on0: true, ok0: 100, ms: 0, fresh: true }; });
    return old.concat(add).filter(function (h) { return keepGone || !gone[sid + ':' + h.id]; }).map(function (h) { var k = sid + ':' + h.id; var sent0 = h.fresh ? 0 : n30 * h.events.filter(function (e) { return /^order\./.test(e); }).length + Math.round(n30 * 0.06 * h.events.filter(function (e) { return !/^order\./.test(e); }).length);
      var lost0 = Math.round(sent0 * (100 - h.ok0) / 100); var t = tests.filter(function (x) { return x.hook === h.id; }); var tBad = t.filter(function (x) { return x.code !== 200; }).length; var sent = sent0 + t.length; var lost = lost0 + tBad;
      return Object.assign(h, { on: on[k] === undefined ? h.on0 : !!on[k], gone: !!gone[k], sent: sent, lost: lost, tests: t.length, ok: sent ? Math.round((sent - lost) / sent * 1000) / 10 : h.ok0, weak: !h.fresh && h.ok0 < 90 }); }); };
  // The secret of a webhook, shown once when it is added. Not a real secret: the word "sample" is part of it.
  D.devHookSecret = function (sid, url, n) { var k = D.devKeyMake(sid, 'hook:' + url, n); return 'whsec_' + k.full.slice(3); };
  // The "Try it" of a new key: a request that the key may make, the safest first (reading before changing). Real records of the store in it.
  D.devTry = function (sim, sid, scopes, key) { var s = D.store(sid); var v = sim.per[sid]; var o = v.rows[0]; var pr = v.prods[0]; var va = pr.variants[0]; var st = sim.stockOf(va.sku); var base = 'https://' + s.host + '/api/commerce/v1';
    var R = { 'orders:read': ['GET', '/orders?page[size]=2'], 'products:read': ['GET', '/products?page[size]=2'], 'customers:read': ['GET', '/customers?page[size]=2'], 'payouts:read': ['GET', '/payouts?page[size]=2'],
      'stock:write': ['PATCH', '/variants/' + va.id, { data: { type: 'variant', id: va.id, attributes: { on_hand: st.onHand } } }], 'orders:write': ['PATCH', '/orders/' + o.id, { data: { type: 'order', id: o.id, attributes: { note: 'Checked by the till' } } }],
      'products:write': ['PATCH', '/products/' + pr.id, { data: { type: 'product', id: pr.id, attributes: { name: pr.name } } }], 'webhooks:write': ['GET', '/webhooks'] };
    var pick = ['orders:read', 'products:read', 'customers:read', 'payouts:read', 'webhooks:write', 'stock:write', 'orders:write', 'products:write'].filter(function (x) { return scopes.indexOf(x) >= 0; })[0] || scopes[0]; var r = R[pick] || R['orders:read'];
    return { scope: pick, text: 'curl' + (r[0] === 'GET' ? '' : ' -X ' + r[0]) + ' "' + base + r[1] + '" \\\n  -H "Accept: application/vnd.api+json" \\\n' + (r[2] ? '  -H "Content-Type: application/vnd.api+json" \\\n' : '') + '  -H "Authorization: Bearer ' + key + '"' + (r[2] ? ' \\\n  -d \'' + JSON.stringify(r[2]) + '\'' : '') }; };
  // The event an order last told the outside, read from its state.
  D.devEventOf = function (o) { return o.pay === 'canceled' ? 'order.cancelled' : (o.pay === 'refunded' || o.pay === 'partial' ? 'refund.created' : (o.ful === 'delivered' ? 'order.delivered' : (o.ful === 'shipped' || o.ful === 'part' ? 'order.shipped' : (o.pay === 'pending' || o.pay === 'failed' ? 'order.placed' : 'order.paid')))); };
  var devHash = function (t) { var h = 11; String(t).split('').forEach(function (c) { h = (h * 31 + c.charCodeAt(0)) % 100003; }); return h; };
  // The newest deliveries of a store, built from its real orders: one for each webhook that listens to the event of the order (a webhook that is off or
  // was removed keeps what it got before: that is history). The failed ones follow the 30-day rate of each webhook: its share of the list, and at least one
  // when it lost 10 or more in 30 days. The tests of "Send a test" come first, marked test. orders: the orders of that store; hooks: D.devHooksNow(S, sid, v, true).
  D.devDeliveries = function (S, sid, orders, hooks) { var out = [];
    orders.forEach(function (o) { var last = D.devEventOf(o); var evs = [last].concat(last === 'order.paid' || last === 'order.placed' ? [] : ['order.paid']);
      hooks.filter(function (h) { return !h.fresh; }).forEach(function (h) { var ev = evs.filter(function (e) { return h.events.indexOf(e) >= 0; })[0]; if (!ev) { return; }
        var x = devHash(o.id + ':' + h.id + ':' + ev); var first = ev === 'order.placed' || (ev === 'order.paid' && last === 'order.paid');
        out.push({ id: o.id + ':' + h.id, order: o, hook: h, ev: ev, x: x, bad: false, test: false, ago: first ? o.ago : o.ago * (0.3 + (x % 40) / 100) }); }); });
    hooks.forEach(function (h) { var mine = out.filter(function (d) { return d.hook === h; }); var k = Math.min(mine.length, Math.max(Math.round(mine.length * (100 - h.ok0) / 100), h.lost >= 10 ? 1 : 0));
      mine.slice().sort(function (a, b) { return b.x - a.x; }).slice(0, k).forEach(function (d) { d.bad = true; }); });
    out.forEach(function (d) { var h = d.hook; var x = d.x; d.code = d.bad ? (h.ms > 2000 ? 504 : 500) : 200; d.tries = d.bad ? 2 + x % 3 : 1; d.ms = d.bad ? (h.ms > 2000 ? 10000 : Math.round(h.ms * 1.8)) : Math.max(18, Math.round(h.ms * (0.7 + (x % 60) / 100))); });
    out.sort(function (a, b) { return a.ago - b.ago; });
    var tests = D.devTestsOf(S, sid).reverse().map(function (t) { var h = hooks.filter(function (y) { return y.id === t.hook; })[0]; return h ? { id: 'test:' + t.id, order: null, hook: h, ev: t.ev, bad: t.code !== 200, test: true, code: t.code, tries: 1, ms: t.ms, ago: 0 } : null; }).filter(Boolean);
    return tests.concat(out); };
  // A sample body of an event, with a real record of the store in it (o0: the order of a delivery). No empty value: a field with nothing to say is left out.
  D.DEV_BOARD = { order: 'Orders', refund: 'Orders', 'return': 'Returns', product: 'Products', variant: 'Stock', cart: 'Carts', customer: 'Customers', discount: 'Discounts', payout: 'Payouts' };
  D.devBody = function (name, sim, sid, o0) { var v = sim.per[sid]; var s = D.store(sid); var rows = v.rows; var rec = (D.EVENTS_OUT.filter(function (e) { return e[0] === name; })[0] || ['', '', 'order'])[2];
    var amt = function (n) { return Number(n).toFixed(D.CUR[s.cur].dec); }; var iso = function (min) { var d = new Date(D.date(min, true)); var p = function (n) { return (n < 10 ? '0' : '') + n; }; return isNaN(d.getTime()) ? D.date(min, true) : d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate()) + 'T' + p(d.getHours()) + ':' + p(d.getMinutes()) + ':00Z'; };
    var o = o0 || (rec === 'discount' ? rows.filter(function (x) { return x.coupon; })[0] : rows.filter(function (x) { return D.devEventOf(x) === name; })[0]) || rows[0]; var c = D.cust(o.cust); var pr = v.prods[0]; var va = pr.variants[0]; var st = sim.stockOf(va.sku); var po = D.payouts(sim, sid, sim.S)[0]; var cart = D.CARTS[sid][0]; var data;
    if (rec === 'order') { data = { type: 'order', id: o.id, attributes: { number: o.no, payment: o.pay, fulfilment: o.ful, total: amt(o.total), currency: o.cur, items: o.items, placed_at: iso(o.ago) }, relationships: { customer: { data: { type: 'customer', id: c.id } } } }; }
    else if (rec === 'refund') { data = { type: 'refund', id: 'rf_' + o.id, attributes: { order: o.no, amount: amt(o.refunded || o.total), currency: o.cur, reason: o.why || 'Asked for by the buyer' } }; }
    else if (rec === 'return') { data = { type: 'return', id: 'rt_' + o.id, attributes: { order: o.no, state: 'requested', items: o.items } }; }
    else if (rec === 'product') { data = { type: 'product', id: pr.id, attributes: { name: pr.name, status: pr.status, variants: pr.variants.length, price_from: amt(va.price), currency: s.cur } }; }
    else if (rec === 'variant') { data = { type: 'variant', id: va.id, attributes: { sku: va.sku, product: pr.name, on_hand: st.onHand, available: st.avail, low_under: st.lowAt } }; }
    else if (rec === 'cart') { data = { type: 'cart', id: 'cart_' + devHash(cart[0] + sid), attributes: { value: amt(cart[1]), currency: s.cur, left_at_step: cart[3], minutes_ago: cart[2], known_buyer: cart[0].indexOf('@') > 0 } }; }
    else if (rec === 'customer') { data = { type: 'customer', id: c.id, attributes: { name: c.name, email: c.email, country: c.cc, takes_emails: true } }; }
    else if (rec === 'discount') { data = { type: 'discount', id: String(o.coupon || 'THANKS10').toLowerCase(), attributes: { code: o.coupon || 'THANKS10', order: o.no, taken_off: amt(o.disc || 0), currency: o.cur } }; }
    else { data = { type: 'payout', id: po ? po.id : sid + '-po', attributes: { number: po ? po.no : 'PO', amount: amt(po ? po.net : 0), currency: s.cur, orders: po ? po.orders : 0 } }; }
    return JSON.stringify({ id: 'evt_' + devHash(name + o.id), type: name, created: iso(name === 'order.placed' || name === 'order.paid' ? o.ago : o.ago * 0.4), store: sid, data: data }, null, 2); };
  // One request and its answer, as the JSON:API of the CMS gives it: the two newest paid orders of the store.
  D.devApiSample = function (sim, sid) { var s = D.store(sid); var rows = sim.per[sid].rows; var paid = rows.filter(function (o) { return o.pay === 'paid'; }); var amt = function (n) { return Number(n).toFixed(D.CUR[s.cur].dec); };
    return { req: 'GET /api/commerce/v1/orders?filter[payment]=paid&sort=-placed_at&page[size]=2\nHost: ' + s.host + '\nAccept: application/vnd.api+json\nAuthorization: Bearer mc_' + sid + '_••••••••',
      res: JSON.stringify({ data: paid.slice(0, 2).map(function (o) { return { type: 'order', id: o.id, attributes: { number: o.no, payment: o.pay, fulfilment: o.ful, total: amt(o.total), currency: o.cur } }; }), meta: { count: paid.length }, links: { next: '/api/commerce/v1/orders?filter[payment]=paid&page[size]=2&page[after]=' + (paid[1] ? paid[1].id : 'end') } }, null, 2) }; };
  // The limits of the API. A self-hosted install sets them in its own config; Mishka Cloud adds the calls of the plan (D.PLAN_CAP).
  D.DEV_LIMITS = { perMin: 600, page: 100, body: 1, tries: 5, window: 24 };
  // What Modules and Module both do with a plugin, written once.
  D.PLUG_MASTER = 'Only the owner of this install, a master user of the CMS, can do this. Ask them if it is needed.';
  var devName = function (s) { return s.name.replace(/\.$/, ''); };
  // Why a plugin cannot be switched off in a store right now: asked from D.plugBusy, the one place that knows. '' when it can, or when it is off there already.
  D.PLUG_BUSY_AT = { warehouse: ['Fulfilment', 'Open Fulfilment'], labels: ['Fulfilment', 'Open Fulfilment'], automation: ['Flow', 'Open Order flow'] };
  D.plugBusyIn = function (sim, S, p, sid) { return p.stores.indexOf(sid) >= 0 ? D.plugBusy(S, sid, p.id, sim.per[sid].rows) : ''; };
  D.plugRefuse = function (H, p, s) { var why = D.plugBusyIn(H.sim, H.S, p, s.id); if (!why) { return false; } var at = p.needed ? null : D.PLUG_BUSY_AT[p.id];
    H.toast(p.name + ' stays on in ' + devName(s) + '. ' + why, Object.assign({ tone: p.needed ? 'info' : 'warn' }, at ? { href: at[0] + '.dc.html', linkText: at[1], go: H.go({}, {}) } : {})); return true; };
  // The stores where a plugin is in use right now, each with what waits there: [{s, why}].
  D.plugHeld = function (sim, S, p) { return D.STORES.map(function (s) { return { s: s, why: D.plugBusyIn(sim, S, p, s.id) }; }).filter(function (x) { return !!x.why; }); };
  // Why a plugin cannot be removed or turned off in every store (verb: 'removed' or 'turned off everywhere'). Toasts the reason and answers true when it is held.
  D.plugRefuseAll = function (H, p, verb) { var held = D.plugHeld(H.sim, H.S, p); if (!held.length) { return false; } var at = D.PLUG_BUSY_AT[p.id];
    H.toast(p.name + ' cannot be ' + verb + ' while it is in use in ' + D.many(held.length, 'store') + '. ' + held.map(function (x) { return devName(x.s) + ': ' + x.why; }).join(' '), Object.assign({ tone: 'warn' }, at ? { href: at[0] + '.dc.html', linkText: at[1], go: H.go({}, {}) } : {})); return true; };
  // The switch of a plugin in one store.
  D.plugFlip = function (H, p, s) { return function () { var on = p.stores.indexOf(s.id) >= 0; if (on && D.plugRefuse(H, p, s)) { return; }
    var q = {}; q[s.id + ':' + p.id] = !on; H.act({ plug: q }, p.name + (on ? ' is off in ' : ' is on in ') + devName(s) + '.', { tone: on ? 'warn' : 'ok' }); }; };
  D.plugUpdate = function (H, p) { return !H.sim.master ? H.say(D.PLUG_MASTER, { tone: 'info' }) : H.ask({ title: 'Update ' + p.name + ' to ' + p.next + '?', text: (p.news ? 'New in ' + p.next + ': ' + p.news + ' ' : '') + 'A plugin is updated for the whole install, so every store that uses it gets the new version at once. It takes about a minute and the checkout stays open.', ok: 'Update',
    then: function () { var q = {}; q[p.id] = p.next; H.act({ plugVer: q }, p.name + ' is updated to ' + p.next + '.', { tone: 'ok' }); } }); };
  D.plugMay = function (p) { return p.may.map(function (x) { return x.charAt(0).toLowerCase() + x.slice(1); }).join('; '); };
  // Installs a plugin of the library (or one that was removed) and turns it on in the stores named.
  D.plugInstall = function (H, p, ids) { var now = H.now(); var add = now.plugAdd || []; var gone = now.plugGone || []; var patch = {}; var q = {};
    if (p.lib && add.indexOf(p.id) < 0) { patch.plugAdd = add.concat([p.id]); } if (gone.indexOf(p.id) >= 0) { patch.plugGone = gone.filter(function (x) { return x !== p.id; }); }
    D.STORES.forEach(function (s) { q[s.id + ':' + p.id] = ids.indexOf(s.id) >= 0; }); patch.plug = q;
    var names = D.STORES.filter(function (s) { return ids.indexOf(s.id) >= 0; }).map(devName);
    H.act(patch, p.name + ' is installed and on in ' + (names.length > 1 ? names.slice(0, -1).join(', ') + ' and ' + names[names.length - 1] : names[0]) + '.', { tone: 'ok', href: 'Module.dc.html', linkText: 'Open it', go: H.go({ plug: p.id }) }); };
  // The Install button. In one store it asks and turns the plugin on there; a master in All stores picks the stores in a form.
  D.plugInstallDo = function (H, p, sid) { if (!H.sim.master) { return H.say(D.PLUG_MASTER, { tone: 'info' }); } var bill = p.price === 'Paid' ? 'Its maker, ' + p.by + ', bills ' + D.plugPrice(p) + ' for the install.' : '';
    if (sid) { return H.ask({ title: 'Install ' + p.name + '?', text: p.what + ' It will ' + D.plugMay(p) + '. ' + (bill ? bill + ' ' : '') + 'It is turned on in ' + devName(D.store(sid)) + ' and stays off in the other stores until they turn it on.', ok: 'Install', then: function () { D.plugInstall(H, p, [sid]); } }); }
    H.forms['inst_' + p.id] = { title: 'Install ' + p.name, sub: p.what, icon: 'download', w: 560, submit: 'Install',
      fields: [{ k: 'stores', label: 'Turn it on in', kind: 'multi', req: true, reqText: 'Pick at least one store.', span: 2, opts: D.STORES.map(function (s) { return [s.id, devName(s)]; }), help: 'A store that is left out can turn it on later.' },
        { k: 'info', kind: 'info', span: 2, label: 'It will ' + D.plugMay(p) + '.' + (bill ? ' ' + bill : '') }], done: function (v) { D.plugInstall(H, p, v.stores || []); } };
    return H.form('inst_' + p.id, { stores: D.STORES.map(function (s) { return s.id; }) }); };
  // An enterprise plugin is not installed with one press: the panel says how it goes.
  D.plugTalk = function (H, p, more) { var master = !!H.sim.master; if (!master) { return H.say(D.PLUG_MASTER, { tone: 'info' }); } return H.drawer({ title: 'Talk to Mishka about ' + p.name, sub: 'An enterprise plugin is set up together with Mishka, for your own systems.', icon: p.icon, tone: 'info', chips: [['Enterprise', 'mute'], ['By agreement', 'info'], ['Version ' + p.ver, 'mute']],
    sections: [{ t: 'What it does', text: p.what }, { t: 'What it adds', list: p.adds.map(function (a) { return { t: a[0], n: a[1], tone: 'info' }; }) }, { t: 'What it may do', chips: p.may },
      { t: 'How it goes', list: [{ t: 'A call of 30 minutes', n: 'What you run today and what has to stay in step.', r: 'first', tone: 'ok' }, { t: 'A test install', n: 'On a copy of one store, with your own records.', r: 'then', tone: 'info' }, { t: 'Go live, store by store', n: 'With someone from Mishka on the line.', r: 'last', tone: 'info' }] },
      { note: master ? 'The request goes from the account of this install, so Mishka knows which stores you run.' : 'Only the owner of this install can ask for an enterprise plugin.', tone: master ? 'info' : 'warn' }],
    actions: [{ label: 'Ask for a call', kind: 'primary', do: function () { H.toast(master ? 'Your request for ' + p.name + ' is sent. Mishka answers within a working day, to the email of the account.' : D.PLUG_MASTER, { tone: master ? 'ok' : 'info' }); } }].concat(more ? [{ label: 'See the plugin', file: 'Module', sel: { plug: p.id } }] : []) }); };
