  // Payments. A provider is a plugin of Mishka Pay; each store has its own account and keys.
  D.PROV = {
    stripe: { name: 'Stripe', what: 'Cards, wallets and the local ways to pay', icon: 'card', tile: '#f2f1fc', ink: '#4f4bcc', methods: ['card', 'apple', 'konbini'], days: 2, api: 'the newest API version, Accounts v2' },
    paypal: { name: 'PayPal', what: 'The PayPal button and pay later', icon: 'coin', tile: '#eef1fb', ink: '#3d55b8', methods: ['paypal'], days: 1, api: 'Orders v2' },
    cod: { name: 'Cash on delivery', what: 'The courier takes the money at the door', icon: 'truck', tile: '#fdf3dc', ink: '#8a5a00', methods: ['cod'], manual: true, days: 7, api: '' },
    bank: { name: 'Bank transfer', what: 'The buyer pays your bank directly', icon: 'bank', tile: '#edf7f1', ink: '#177a53', methods: ['bank'], manual: true, days: 0, api: '' }
  };
  D.PROV_OF = { card: 'stripe', apple: 'stripe', konbini: 'stripe', paypal: 'paypal', cod: 'cod', bank: 'bank' };
  D.STORE_PROV = { kiln: ['stripe', 'bank'], matcha: ['stripe'], dar: ['stripe', 'paypal', 'cod'] };
  D.ACCT = { kiln: { stripe: 'acct •••• 4KQ2', bank: 'First Cascade Bank •••• 4821' }, matcha: { stripe: 'acct •••• 9TLM', bank: 'みずほ銀行 •••• 0715' }, dar: { stripe: 'acct •••• 7XWD', paypal: 'merchant •••• Q8N4', bank: 'Emirates NBD •••• 6630' } };
  D.METHOD_NOTE = { card: 'Visa, Mastercard, Amex and the local cards', apple: 'One touch on a phone, no typing', konbini: 'The buyer pays in cash at a convenience store within 3 days', paypal: 'The buyer signs in to PayPal', cod: 'Cash to the courier, paid out weekly', bank: 'Held until the money arrives, 1 to 3 days' };
  D.METHOD_ICON = { card: 'card', apple: 'phone', konbini: 'store', paypal: 'coin', cod: 'truck', bank: 'bank' };
  D.provsNow = function (S, sid) { var pp = (S && S.prov) || {}; var mix = D.DASH[sid].pay;
    return Object.keys(D.PROV).map(function (id) { var p = D.PROV[id]; var q = pp[sid + ':' + id] || {}; var base = D.STORE_PROV[sid].indexOf(id) >= 0; var on = q.on === undefined ? base : q.on;
      var share = mix.filter(function (m) { return D.PROV_OF[m[0]] === id; }).reduce(function (a, m) { return a + m[1]; }, 0);
      return Object.assign({ id: id, on: on, base: base, test: !!q.test, share: on ? share : 0, share0: share, gone: base && !on && share > 0, store: sid, acct: (D.ACCT[sid] || {})[id] || '' }, p, { days: id === 'stripe' ? D.PAYCYCLE[sid][1] : p.days }); }); };
  D.methodsNow = function (S, sid) { var mm = (S && S.meth) || {}; var provs = D.provsNow(S, sid); var mix = D.DASH[sid].pay; var order = ((S && S.methOrder) || {})[sid];
    var list = []; provs.forEach(function (p) { p.methods.forEach(function (m) { var x = mix.filter(function (r) { return r[0] === m; })[0]; var here = m !== 'konbini' || sid === 'matcha';
      if (here) { var off = mm[sid + ':' + m]; list.push({ id: m, name: D.METHOD[m], note: D.METHOD_NOTE[m], icon: D.METHOD_ICON[m], prov: p, live: p.on, on: p.on && (off === undefined ? (!!x || p.manual) : !off), share: x ? x[1] : 0, ok: x ? x[2] : 0 }); } }); });
    if (order) { list.sort(function (a, b) { return (order.indexOf(a.id) < 0 ? 99 : order.indexOf(a.id)) - (order.indexOf(b.id) < 0 ? 99 : order.indexOf(b.id)); }); } else { list.sort(function (a, b) { return (b.on ? 1 : 0) - (a.on ? 1 : 0) || b.share - a.share; }); }
    return list; };
  D.feeOf = function (s, amount) { return amount * s.feePct / 100 + s.feeFix; };
  D.HOOKS = { stripe: ['payment_intent.succeeded', 'charge.refunded', 'payout.paid', 'charge.dispute.created', 'payment_intent.payment_failed'], paypal: ['PAYMENT.CAPTURE.COMPLETED', 'PAYMENT.CAPTURE.REFUNDED', 'CUSTOMER.DISPUTE.CREATED'] };

  // Tax. Commerce keeps no tax tables: the tax service of the provider answers for each cart. Thresholds are sample values.
  D.TAX = {
    kiln: { incl: false, service: 'Stripe Tax', home: 'Oregon, United States', homeNote: 'Oregon has no sales tax, so nothing is added to an order that stays in the state.', regs: [],
      watch: [['WA', 'Washington', 91400, 100000, 6.5], ['IL', 'Illinois', 38100, 100000, 6.25], ['CA', 'California', 212300, 500000, 7.25], ['TX', 'Texas', 148200, 500000, 6.25], ['NY', 'New York', 96800, 500000, 4]],
      classes: [['General goods', 'Tableware, vases, sets', 7], ['Gift cards', 'No tax when sold, taxed when used', 1]] },
    matcha: { incl: true, service: 'Stripe Tax', home: 'Kyoto, Japan', homeNote: 'Prices on the site already hold the consumption tax, as buyers in Japan expect.', regs: [['JP', 'Japan', 'Consumption tax', 10, 'T •••• 5521', 'home']], watch: [],
      classes: [['Standard, 10%', 'Teaware and sets', 8], ['Reduced, 8%: food and drink', 'No product uses it yet', 0]] },
    dar: { incl: true, service: 'Stripe Tax', home: 'Dubai, United Arab Emirates', homeNote: 'Prices on the site already hold the VAT.', regs: [['AE', 'United Arab Emirates', 'VAT', 5, 'TRN •••• 3003', 'home']],
      watch: [['SA', 'Saudi Arabia', 214000, 375000, 15]], classes: [['Standard, 5%', 'Coffee, pots and cups', 6]] }
  };
  D.taxNow = function (S, sid, v) { var t = D.TAX[sid]; var s = D.store(sid); var reg = D.cfg(S, sid, 'taxReg', {}); var incl = D.cfg(S, sid, 'taxIncl', t.incl);
    var watch = t.watch.map(function (w) { var pct = w[2] / w[3] * 100; var isReg = !!reg[w[0]]; return { id: w[0], name: w[1], sold: w[2], limit: w[3], rate: w[4], pct: pct, reg: isReg, tone: isReg ? 'ok' : (pct >= 85 ? 'bad' : (pct >= 40 ? 'warn' : 'mute')) }; });
    var collected = s.rate ? v.gross30 * s.rate / (100 + s.rate) : 0;
    var fresh = watch.filter(function (w) { return w.reg; }); var more = fresh.reduce(function (a, w) { return a + w.sold / 12 * w.rate / 100; }, 0);
    return { t: t, incl: incl, watch: watch, collected: collected, more: more, fresh: fresh, regs: t.regs.concat(watch.filter(function (w) { return w.reg; }).map(function (w) { return [w.id, w.name, 'Sales tax', w.rate, D.cfg(S, sid, 'taxNo', {})[w.id] || 'not added yet', 'new']; })) }; };

  // Payouts: what the provider sends to the bank. Built from the same days as the sales chart.
  D.PAYCYCLE = { kiln: ['Every working day', 2, 1], matcha: ['Every Friday', 4, 7], dar: ['Every working day', 3, 1] };
  // The schedule a store is paid on: the one it started with, or the one picked on Payouts. Every board that names it reads this.
  D.CYCLES = { day: ['Every working day', 'every working day', 1, 'tomorrow', 'Daily'], week: ['Every Friday', 'every Friday', 7, 'Friday', 'Weekly'], month: ['On the 1st of each month', 'on the 1st of each month', 30, 'Jan 1', 'Monthly'] };
  D.payCycle = function (S, sid) { var c0 = D.PAYCYCLE[sid]; var key = D.cfg(S, sid, 'cycle', c0[2] === 7 ? 'week' : 'day'); var c = D.CYCLES[key] || D.CYCLES.day;
    return { key: D.CYCLES[key] ? key : 'day', label: c[0], low: c[1], len: c[2], next: c[3], short: c[4], settle: c0[1], min: D.cfg(S, sid, 'minPay', 0) }; };
  // Providers that build a payout (not cash on delivery or bank transfer). With none connected, no new payout builds up.
  D.payProvs = function (S, sid) { return D.provsNow(S, sid).filter(function (p) { return !p.manual; }); };
  // Payouts made with "Pay out now", kept in the shared store as payNow {store: [{amt, n}]}.
  D.payNowOf = function (S, sid) { return (((S && S.payNow) || {})[sid]) || []; };
  // The balance of a store: what is ready for the bank (less what was paid out early) and what still settles.
  D.balance = function (sim, S, sid) { var v = sim.per[sid]; var early = D.payNowOf(S, sid).reduce(function (a, x) { return a + x.amt; }, 0);
    return { ready: Math.max(0, Math.round((D.store(sid).base.avail - early) * 100) / 100), settling: v.pending, early: early }; };
  // One day of sales through providers, as a payout counts it.
  D.payDay = function (sim, sid, idx) { var v = sim.per[sid]; var s = v.s; return v.days[idx] * D.byProv(sid); };
  // Payouts of the last 30 days, newest first: the sales of each period of the schedule, after the days the provider holds them.
  D.payouts = function (sim, sid, S) { var v = sim.per[sid]; var s = v.s; var days = v.days; var cyc = D.payCycle(S, sid); var cloud = sim.cloud; var plan = D.PLANS[s.plan]; var dec = D.CUR[s.cur].dec;
    var r = function (x) { var k = Math.pow(10, dec); return Math.round(x * k) / k; }; var pre = cyc.len === 7 ? 480 : (cyc.len === 30 ? 120 : 2210);
    var out = []; var last = days.length - 1 - cyc.settle; var i = 0;
    for (var top = last; top >= 0; top -= cyc.len) { var gross = 0; var span = [];
      for (var d = 0; d < cyc.len; d++) { var idx = top - d; if (idx >= 0) { gross += D.payDay(sim, sid, idx); span.push(days.length - 1 - idx); } }
      var orders = Math.max(1, Math.round(gross / s.aov)); var h = (i * 37 + sid.length * 11) % 9; var refunds = h < 2 ? Math.round(s.aov * (1 + h) * 100) / 100 : 0;
      var fee = gross * s.feePct / 100 + orders * s.feeFix; var platform = cloud ? gross * plan.fee / 100 : 0; var net = gross - refunds - fee - platform;
      var ago = i * cyc.len * 1440 + 300; var state = i === 0 ? 'way' : ((sid === 'dar' && i === 4 && !D.cfg(S, sid, 'payoutFixed', false)) ? 'back' : 'paid');
      out.push({ id: sid + '-po' + (i + 1), no: 'PO-' + pre + '-' + String(90 - i), i: i, gross: r(gross), orders: orders, refunds: r(refunds), fee: r(fee), platform: r(platform), net: r(net), ago: ago, from: Math.max.apply(null, span), to: Math.min.apply(null, span), state: state, store: sid, cur: s.cur }); i++; }
    var early = D.payNowOf(S, sid).map(function (x, j) { return { id: sid + '-now' + (j + 1), no: 'PO-' + pre + '-' + String(91 + j), i: -1, early: true, gross: x.amt, orders: x.n, refunds: 0, fee: 0, platform: 0, net: x.amt, ago: 1, from: 0, to: 0, state: 'way', store: sid, cur: s.cur }; }).reverse();
    return early.concat(out); };
  // The last 30 days of sales through providers, from the sale to the bank. Payments and Payouts both read it.
  // Why a payment did not go through. Each failed order gets one reason, read from its id, so the same order always has the same reason.
  D.FAIL_WHY = [['declined', 'The bank declined the card', 46, '#c8546d'], ['check', 'The check of the bank was not finished', 31, '#e2a53a'], ['funds', 'Not enough money', 15, '#6d69e6'], ['other', 'Something else', 8, '#a8a5a0']];
  D.failWhy = function (id) { var h = 7; var t = String(id); for (var i = 0; i < t.length; i++) { h = (h * 31 + t.charCodeAt(i)) % 10007; } var k = (h * 7919) % 100; var at = 0; for (var j = 0; j < D.FAIL_WHY.length; j++) { at += D.FAIL_WHY[j][2]; if (k < at) { return D.FAIL_WHY[j]; } } return D.FAIL_WHY[D.FAIL_WHY.length - 1]; };
  // The failed payments of the last 30 days of one store, n of them: the failed orders on Orders first, then the older ones of the month (ids store:f1, store:f2...). Each reason is counted, so the parts add up to n.
  D.failsOf = function (sim, sid, n) { var v = sim.per[sid]; var drawn = v ? v.rows.filter(function (o) { return o.pay === 'failed' && o.ago < 43200; }).map(function (o) { return o.id; }) : []; var all = Math.max(n || 0, drawn.length); var ids = drawn.slice();
    for (var i = 1; ids.length < all; i++) { ids.push(sid + ':f' + i); } var c = {}; ids.forEach(function (id) { var w = D.failWhy(id); c[w[0]] = (c[w[0]] || 0) + 1; });
    return { n: all, ids: ids, why: D.FAIL_WHY.map(function (w) { return { id: w[0], t: w[1], bg: w[3], n: c[w[0]] || 0 }; }) }; };
  // How many payments failed in the last 30 days of one store, from the share that goes through by method. Main, Reports and Payments read it, and All stores adds the stores up, so the figure and its reasons are one number.
  D.failN = function (sim, sid) { var v = sim.per[sid]; if (!v) { return 0; } var mix = D.DASH[sid].pay; var ok = mix.reduce(function (a, x) { return a + x[1] * x[2]; }, 0) / Math.max(1, mix.reduce(function (a, x) { return a + x[1]; }, 0)); return D.failsOf(sim, sid, Math.round(v.orders30 * (100 - ok) / 100)).n; };
  D.failAll = function (sim) { return sim.ids.reduce(function (a, id) { return a + D.failN(sim, id); }, 0); };
  D.pay30 = function (sim, sid, S) { var v = sim.per[sid]; var s = v.s; var cyc = D.payCycle(S, sid); var plan = D.PLANS[s.plan]; var list = D.payouts(sim, sid, S).filter(function (p) { return !p.early; });
    var sum = function (l, k) { return l.reduce(function (a, p) { return a + p[k]; }, 0); }; var hold = 0; for (var d = 0; d < cyc.settle; d++) { hold += D.payDay(sim, sid, v.days.length - 1 - d); }
    var holdN = Math.round(hold / s.aov); var holdFee = hold * s.feePct / 100 + holdN * s.feeFix; var holdPlat = sim.cloud ? hold * plan.fee / 100 : 0;
    var paid = list.filter(function (p) { return p.state === 'paid'; });
    // The fee of Mishka Cloud is one number everywhere (v.feeMonth); what is held is what is left, so the parts always add up.
    var G = sum(list, 'gross') + hold; var R = sum(list, 'refunds'); var F = sum(list, 'fee') + holdFee; var P = sim.cloud ? v.feeMonth : 0; var sent = sum(list, 'net');
    return { gross: G, refunds: R, fee: F, platform: P, sent: sent, hold: Math.max(0, G - R - F - P - sent), banked: sum(paid, 'net'), nPaid: paid.length, n: list.length, orders: sum(list, 'orders') + holdN, settle: cyc.settle }; };
  D.POSTATE = { way: D.pill('info', 'On its way'), paid: D.pill('ok', 'In the bank'), back: D.pill('bad', 'Sent back') };

