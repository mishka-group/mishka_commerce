  // The overview dashboard: visits, the buying funnel, channels, money, payments, places and hours.
  // Sample numbers that follow the sales of the view, so a store switch or a new order moves all of them.
  var dshR = function (seed, i) { var x = Math.sin((seed + 1) * 12.9898 + (i + 1) * 78.233) * 43758.5453; return x - Math.floor(x); };
  var dshSum = function (a) { return a.reduce(function (x, y) { return x + y; }, 0); };
  D.CHAN = { search: ['Search engines', 'search'], direct: ['Typed the address', 'link'], social: ['Instagram and TikTok', 'photo'], mail: ['Newsletter', 'mail'], blog: ['Blog of this site', 'book'], ref: ['Other sites', 'ext'] };
  D.CHAN_NOTE = { search: 'People who searched and pressed a result. The page titles and addresses of the products decide this.', direct: 'People who know the shop: they typed the address or used a bookmark.', social: 'Links in posts, stories and the profile.', mail: 'Links in the emails of the store. The best buy rate, because these people asked to hear from you.',
    blog: 'Readers of a blog post or a document of this CMS site who went on to a product. No other shop system has this for free: the content and the shop are one site.', ref: 'Links on sites that are not yours: a magazine, a gift guide, a partner.' };
  D.DASH = {
    kiln: { seed: 3, conv: 2.4, saw: 62, cart: 11.5, chk: 5.2, cogs: 34, tax: 6.1, ship: 8.5, disc: 4.2, goal: 52000, peak: 20, wk: [0.86, 0.82, 0.9, 0.96, 1.05, 1.28, 1.22], speed: [1.3, 94, 2.1],
      chan: [['search', 34, 2.1], ['direct', 21, 3.4], ['social', 19, 1.2], ['mail', 11, 5.8], ['blog', 9, 3.1], ['ref', 6, 1.6]], pay: [['card', 63, 97.1], ['apple', 29, 98.9], ['bank', 8, 91]],
      places: [['United States', 78, 3.4], ['Canada', 9, 7.1], ['United Kingdom', 5, 9.2], ['Germany', 3, 10.5], ['Australia', 2, 12.4]], more: 17,
      find: [['mug', 212, 6], ['teapot', 96, 2], ['gift card', 71, 0], ['plates', 64, 3], ['matcha bowl', 38, 0]],
      events: [[24, 'Newsletter: the winter glazes'], [11, 'Kiln firing 47 came in'], [5, 'WELCOME10 shared on Instagram']] },
    matcha: { seed: 11, conv: 3.1, saw: 71, cart: 13.2, chk: 6, cogs: 41, tax: 9.1, ship: 6, disc: 2.1, goal: 3400000, peak: 21, wk: [0.92, 0.9, 0.93, 0.95, 1.02, 1.1, 1.3], speed: [0.8, 97, 0.9],
      chan: [['search', 41, 2.9], ['direct', 24, 4.1], ['social', 12, 1.5], ['mail', 9, 6.2], ['blog', 11, 3.6], ['ref', 3, 1.9]], pay: [['card', 58, 96.4], ['konbini', 27, 88.5], ['apple', 15, 99.1]],
      places: [['Japan', 71, 1.4], ['United States', 9, 6.8], ['France', 6, 7.5], ['South Korea', 5, 4.2], ['Taiwan', 3, 4.6]], more: 11,
      find: [['matcha', 340, 3], ['whisk', 122, 1], ['gift', 88, 2], ['hojicha latte', 61, 0], ['iron teapot', 44, 0]],
      events: [[20, 'New harvest sencha listed'], [8, 'Gift sets on the home page']] },
    dar: { seed: 19, conv: 3.8, saw: 66, cart: 14.8, chk: 7.1, cogs: 38, tax: 4.8, ship: 7, disc: 3.3, goal: 172000, peak: 22, wk: [0.9, 0.92, 0.95, 1.08, 1.3, 1.22, 0.94], speed: [0.6, 96, 0.6],
      chan: [['search', 26, 2.8], ['direct', 27, 5.2], ['social', 28, 2.4], ['mail', 8, 7.1], ['blog', 6, 3.9], ['ref', 5, 2.2]], pay: [['card', 46, 96.8], ['cod', 31, 93.5], ['apple', 14, 99], ['paypal', 9, 95.2]],
      places: [['United Arab Emirates', 68, 1], ['Saudi Arabia', 14, 3.1], ['Qatar', 7, 2.8], ['Kuwait', 5, 3.3], ['Bahrain', 3, 2.9]], more: 6,
      find: [['قهوة عربية', 188, 2], ['espresso', 140, 2], ['dallah', 96, 1], ['decaf', 71, 0], ['capsules', 58, 0]],
      events: [[17, 'Yemen Haraz back in stock'], [6, 'Free delivery weekend']] }
  };
  D.LEAKS = [
    ['Left before seeing a product', [['Left from the home page', 46], ['Left from a blog post', 31], ['Searched the site and found nothing', 23]]],
    ['Saw a product and did not add it', [['Looked at one product and left', 58], ['The option they wanted was sold out', 24], ['Read the shipping page and left', 18]]],
    ['Added to the cart and did not check out', [['Left the cart open', 67], ['Tried a code that did not work', 12], ['Went back to look at more products', 21]]],
    ['Started the checkout and did not pay', [['Stopped at the shipping step', 44], ['Stopped at the payment step', 38], ['The payment failed', 18]]]
  ];
  var dshHour = function (id, h) { var g = function (m, s) { return Math.exp(-Math.pow(h - m, 2) / (2 * s * s)); }; return 0.05 + 0.5 * g(12.5, 2.2) + g(D.DASH[id].peak, 2.4) + 0.28 * g(16.5, 2); };
  D.dash = function (sim, range) {
    var ids = sim.ids; var all = sim.all; var per = sim.per;
    var usd = function (id) { return all ? D.CUR[per[id].cur].usd : 1; };
    var w = {}; var ws = 0; ids.forEach(function (id) { w[id] = per[id].gross30 * D.CUR[per[id].cur].usd; ws += w[id]; }); ids.forEach(function (id) { w[id] = w[id] / (ws || 1); });
    var mixed = function (k) { return ids.reduce(function (a, id) { return a + D.DASH[id][k] * w[id]; }, 0); };
    var seed = ids.reduce(function (a, id) { return a + D.DASH[id].seed; }, 0);
    var days = sim.days; var g30 = sim.gross30 || 1; var conv = mixed('conv');
    var cur; var prev; var labels; var unit; var i;
    if (range === '7') { cur = days.slice(-7); prev = days.slice(-14, -7); labels = cur.map(function (v, k) { return D.day((6 - k) * 1440); }); unit = 'day'; }
    else if (range === '90') { var wkv = [0, 1, 2, 3].map(function (k) { return dshSum(days.slice(2 + k * 7, 9 + k * 7)); }); var base = dshSum(wkv) / 4; cur = []; labels = [];
      for (i = 0; i < 13; i++) { cur.push(i >= 9 ? wkv[i - 9] : base * (0.7 + 0.3 * i / 9) * (0.9 + dshR(seed + 31, i) * 0.2)); labels.push('Week of ' + D.day((12 - i) * 10080 + 6 * 1440)); }
      prev = cur.map(function (v, k) { return v * (0.74 + dshR(seed + 33, k) * 0.14); }); unit = 'week'; }
    else if (range === '365') { cur = []; labels = []; for (i = 0; i < 12; i++) { var back = 11 - i; var mo = ((10 - back) % 12 + 12) % 12; cur.push(back === 0 ? g30 : g30 * (0.52 + 0.48 * i / 11) * (mo === 11 ? 1.42 : (mo === 10 ? 1.12 : 1)) * (0.92 + dshR(seed + 41, i) * 0.16)); labels.push(MON[mo] + (mo === 11 ? ' 2025' : '')); }
      prev = cur.map(function (v, k) { return v * (0.6 + dshR(seed + 43, k) * 0.12); }); unit = 'month'; }
    else { cur = days.slice(); prev = days.map(function (v, k) { return (k === 29 ? days[22] : v) * (0.8 + dshR(seed + 5, k) * 0.2); }); labels = cur.map(function (v, k) { return D.day((29 - k) * 1440); }); unit = 'day'; }
    var total = dshSum(cur); var ptotal = dshSum(prev);
    var oTot = (range === '7' || range === '30' || !range) ? Math.round(sim.orders30 * total / g30) : Math.round(total / sim.avg);
    var raw = cur.map(function (v, k) { return v * (0.93 + dshR(seed + 7, k) * 0.14); }); var rs = dshSum(raw) || 1; var o = raw.map(function (v) { return v / rs * oTot; });
    var vis = o.map(function (v, k) { return v / (conv / 100 * (0.86 + dshR(seed + 9, k) * 0.28)); });
    var po = prev.map(function (v, k) { return v / (sim.avg * (0.98 + dshR(seed + 13, k) * 0.1)); }); var pvis = po.map(function (v, k) { return v / (conv * 0.94 / 100 * (0.86 + dshR(seed + 11, k) * 0.28)); });
    var div = function (a, b) { return a.map(function (v, k) { return b[k] ? v / b[k] : 0; }); };
    var vTot = Math.round(dshSum(vis)); var pvTot = Math.round(dshSum(pvis)); var poTot = Math.round(dshSum(po));
    // The funnel of the same period
    var fr = [100, mixed('saw'), mixed('cart'), mixed('chk'), oTot / Math.max(1, vTot) * 100];
    var funnel = ['Visits', 'Saw a product', 'Added to the cart', 'Started the checkout', 'Paid'].map(function (k, n) { return { k: k, n: n === 4 ? oTot : Math.round(vTot * fr[n] / 100), pct: fr[n] }; });
    // Channels
    var ch = {}; ids.forEach(function (id) { D.DASH[id].chan.forEach(function (c) { ch[c[0]] = ch[c[0]] || { share: 0, cw: 0 }; ch[c[0]].share += c[1] * w[id]; ch[c[0]].cw += c[1] * w[id] * c[2]; }); });
    var worth = { mail: 1.16, blog: 1.1, direct: 1.06, search: 1, ref: 0.94, social: 0.84 };
    var chan = Object.keys(D.CHAN).map(function (k) { var c = ch[k]; return { id: k, name: D.CHAN[k][0], icon: D.CHAN[k][1], visits: vTot * c.share / 100, ow: c.cw, sw: c.cw * worth[k] }; });
    var ows = dshSum(chan.map(function (c) { return c.ow; })) || 1; var sws = dshSum(chan.map(function (c) { return c.sw; })) || 1;
    chan.forEach(function (c) { c.orders = c.ow / ows * oTot; c.sales = c.sw / sws * total; c.conv = c.orders / Math.max(1, c.visits) * 100; c.share = c.sales / (total || 1) * 100; });
    chan.sort(function (a, b) { return b.sales - a.sales; });
    // Money of the last 30 days
    var money = { gross: 0, refunds: 0, tax: 0, ship: 0, fees: 0, plat: 0, cogs: 0, disc: 0 };
    ids.forEach(function (id) { var v = per[id]; var s = v.s; var d = D.DASH[id]; var u = usd(id); var g = v.gross30 * u; var tax = g * (s.incl ? s.rate / (100 + s.rate) : d.tax / 100); var ship = g * d.ship / 100;
      money.gross += g; money.refunds += v.refunded30 * u; money.tax += tax; money.ship += ship; money.fees += g * s.feePct / 100 + s.feeFix * v.orders30 * u; money.plat += sim.cloud ? v.feeMonth * u : 0; money.cogs += (g - tax - ship) * d.cogs / 100; });
    var dsum = D.discSum(sim, sim.S); money.disc = dsum.given; // the same sum as the Discounts board
    money.keep = money.gross - money.refunds - money.tax - money.ship - money.fees - money.plat - money.cogs;
    // How buyers paid
    var pm = {}; ids.forEach(function (id) { D.DASH[id].pay.forEach(function (p) { pm[p[0]] = pm[p[0]] || { share: 0, okw: 0 }; pm[p[0]].share += p[1] * w[id]; pm[p[0]].okw += p[1] * w[id] * p[2]; }); });
    var pay = Object.keys(pm).map(function (k) { return { id: k, name: D.METHOD[k], share: pm[k].share, ok: pm[k].okw / pm[k].share }; }).sort(function (a, b) { return b.share - a.share; });
    var payOk = dshSum(pay.map(function (p) { return p.share * p.ok; })) / 100;
    // Where the parcels go
    var pl = {}; ids.forEach(function (id) { D.DASH[id].places.forEach(function (p) { pl[p[0]] = pl[p[0]] || { share: 0, dw: 0 }; pl[p[0]].share += p[1] * w[id]; pl[p[0]].dw += p[1] * w[id] * p[2]; }); });
    var places = Object.keys(pl).map(function (k) { return { name: k, share: pl[k].share, days: pl[k].dw / pl[k].share, orders: Math.round(sim.orders30 * pl[k].share / 100) }; }).sort(function (a, b) { return b.share - a.share; }).slice(0, 6);
    // Hours of today and of a usual week
    var hw = []; for (i = 0; i < 24; i++) { hw.push(ids.reduce(function (a, id) { return a + w[id] * dshHour(id, i); }, 0)); } var hs = dshSum(hw); hw = hw.map(function (v) { return v / hs; });
    var nowH = NOW_MIN / 60; var cum = dshSum(hw.slice(0, Math.floor(nowH))) + hw[Math.floor(nowH)] * (nowH % 1);
    var weekAgo = Math.max(days[22], cum ? sim.today / cum * 0.88 : 0);
    var hours = hw.map(function (v, h) { var done = h < Math.floor(nowH); var isNow = h === Math.floor(nowH); var share = done ? v : (isNow ? v * (nowH % 1) : 0); return { h: h, today: cum ? sim.today * share / cum * (done ? 0.82 + dshR(seed + 51, h) * 0.36 : 1) : 0, before: weekAgo * v, done: done, now: isNow }; });
    var heat = []; var hmax = 0; var hsum = 0; var peak = { d: 0, h: 0, v: 0 };
    for (var d = 0; d < 7; d++) { var row = []; for (i = 0; i < 24; i++) { var hv = ids.reduce(function (a, id) { return a + w[id] * D.DASH[id].wk[d] * dshHour(id, i); }, 0) * (0.8 + dshR(seed + 60 + d, i) * 0.4); row.push(hv); hsum += hv; if (hv > hmax) { hmax = hv; peak = { d: d, h: i, v: hv }; } } heat.push(row); }
    heat = heat.map(function (row) { return row.map(function (v) { return { n: Math.round(v / hsum * sim.orders30), lvl: v / hmax }; }); });
    var dayShare = heat.map(function (row) { return dshSum(row.map(function (c) { return c.n; })); });
    // Buyers, codes, carts
    // The best buyers are the rows of the Customers board, so a name opens the same person with the same numbers.
    var buyers = D.buyersNow(sim, sim.S).map(function (r) { return { c: r.c, n: r.n, spend: r.spent * usd(r.store) }; }).sort(function (a, b) { return b.spend - a.spend; }).slice(0, 4);
    var newB = Math.round(sim.orders30 * (1 - sim.returning / 100) * 0.92);
    // Codes and offers of the last 30 days: the same list and sums as the Discounts board.
    var codes = dsum.list.map(function (d) { return { id: d.id, code: d.code || 'AUTOMATIC', note: d.name + (all ? ' · ' + D.store(d.store).name : ''), uses: d.uses, sales: d.sales * usd(d.store), given: d.given * usd(d.store) }; }).sort(function (a, b) { return b.sales - a.sales; });
    var find = []; ids.forEach(function (id) { D.DASH[id].find.forEach(function (x) { find.push({ q: x[0], n: x[1], hits: x[2], store: id }); }); }); find.sort(function (a, b) { return b.n * w[b.store] - a.n * w[a.store]; }); if (all) { find = find.filter(function (x, k) { return k % 3 === 0 || x.hits === 0; }).slice(0, 6); }
    var events = []; ids.forEach(function (id) { D.DASH[id].events.forEach(function (e) { events.push({ ago: e[0], text: e[1] + (all ? ' · ' + D.store(id).name : '') }); }); }); events.sort(function (a, b) { return b.ago - a.ago; });
    var n = cur.length; var marks = (unit === 'day') ? events.filter(function (e) { return e.ago < n; }).map(function (e) { return { i: n - 1 - e.ago, text: e.text, when: D.day(e.ago * 1440) }; }) : [];
    var goalBase = all ? dshSum(ids.map(function (id) { return D.DASH[id].goal * D.CUR[per[id].cur].usd; })) : D.DASH[ids[0]].goal;
    return { range: range, unit: unit, labels: labels, n: n, daily: unit === 'day',
      series: { sales: [cur, prev], orders: [o, po], avg: [div(cur, o), div(prev, po)], visits: [vis, pvis], conv: [div(o, vis).map(function (v) { return v * 100; }), div(po, pvis).map(function (v) { return v * 100; })] },
      tot: { sales: total, orders: oTot, avg: total / Math.max(1, oTot), visits: vTot, conv: oTot / Math.max(1, vTot) * 100 }, was: { sales: ptotal, orders: poTot, avg: ptotal / Math.max(1, poTot), visits: pvTot, conv: poTot / Math.max(1, pvTot) * 100 },
      funnel: funnel, chan: chan, money: money, pay: pay, payOk: payOk, failed: D.failAll(sim), places: places, more: Math.round(mixed('more')), placeRest: Math.max(0, 100 - dshSum(places.map(function (p) { return p.share; }))),
      hours: hours, nowH: nowH, cum: cum, weekAgoNow: weekAgo * cum, heat: heat, peak: peak, dayShare: dayShare, speed: [0, 1, 2].map(function (k) { return Math.round(ids.reduce(function (a, id) { return a + D.DASH[id].speed[k] * w[id]; }, 0) * 10) / 10; }),
      visits30: Math.round(sim.orders30 / (conv / 100)), conv: conv, buyers: buyers, newBuyers: newB, ltv: sim.avg * (1 + sim.returning / 100 * 2.7), codes: codes, codeShare: dsum.share, codeUses: dsum.uses, codeSales: dsum.sales, codeGiven: dsum.given, recovered: Math.round(sim.orders30 * 0.021), leftCarts: Math.round(sim.orders30 * 0.31),
      find: find, marks: marks, goalBase: goalBase, monthSoFar: days[28] + days[29], lastMonth: g30 - days[28] - days[29] };
  };
  // People on the shop right now, the open carts and who is at the checkout. The Overview and the live view both read this, so they never differ.
  // The open carts are the carts of the Abandoned carts board (D.cartStats).
  D.shopNow = function (sim, S, T, dh) { dh = dh || D.dash(sim, '30'); var hNow = dh.hours[Math.floor(dh.nowH)];
    var now = Math.max(3, Math.round(dh.visits30 / 30 * (hNow.before / Math.max(1, sim.days[22])) * 0.3)) + [0, 1, 2, 1, 0, -1, 1, 2][Math.floor(T / 5) % 8];
    var open = D.cartStats(sim, S).open; var carts = open.length;
    return { now: now, carts: carts, open: open, chk: Math.min(carts, Math.max(0, Math.round(now * 0.09))), hour: Math.round(now / 0.3) }; };
