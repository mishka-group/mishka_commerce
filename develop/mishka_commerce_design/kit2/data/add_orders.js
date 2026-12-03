  // What the orders boards got after the comparison with other shop platforms: a change after the order is placed, the risk of a payment,
  // credit notes, test orders, a comment that names a CMS user, pickup at the shop, and a return as the buyer asks for it.
  // Shared store of this lane: aRisk {orderId: 'ok' | 'cancel'}, credit {customerId: amount} (the buyers lane reads it), and inside ord[orderId]: aDue, aCn, aPick.
  // The CMS users of a store that a comment can name with @: handle, name, role. The counts are those of D.TEAM.
  D.A_STAFF = { kiln: [['nora', 'Nora Whitfield', 'Owner'], ['ana', 'Ana Morales', 'Shop manager'], ['jonas', 'Jonas Weber', 'Shop manager'], ['theo', 'Theo Grant', 'Packer'], ['lena', 'Lena Fischer', 'Packer'], ['marcus', 'Marcus Bell', 'Packer'], ['ruth', 'Ruth Adeyemi', 'Support']],
    matcha: [['aiko', 'Aiko Tanabe', 'Owner'], ['daichi', 'Daichi Mori', 'Shop manager'], ['kana', 'Kana Ueda', 'Packer']],
    dar: [['salma', 'Salma Qasim', 'Owner'], ['rami', 'Rami Khoury', 'Shop manager'], ['nabil', 'Nabil Aziz', 'Packer'], ['dina', 'Dina Farouk', 'Packer'], ['huda', 'Huda Salem', 'Support']] };
  D.aStaff = function (sid) { return [['master', 'the master of the install', 'Master']].concat(D.A_STAFF[sid] || []).map(function (p) { return { h: p[0], name: p[1], role: p[2] }; }); };
  // The CMS users a comment names: {told: [their names], bad: [handles nobody has]}.
  D.aMentions = function (text, sid) { var staff = D.aStaff(sid); var told = []; var bad = []; (String(text || '').match(/@[A-Za-z][\w.-]*/g) || []).forEach(function (m) { var h = m.slice(1).replace(/[.-]+$/, '').toLowerCase(); var p = staff.filter(function (x) { return x.h === h; })[0];
    if (p) { if (told.indexOf(p.name) < 0) { told.push(p.name); } } else if (bad.indexOf('@' + h) < 0) { bad.push('@' + h); } }); return { told: told, bad: bad }; };

  // The risk of a payment, as the provider gives it: a level and its reasons in plain words. Only a payment that went through a provider has one.
  D.ARISK = st({ low: ['ok', 'Low risk'], look: ['warn', 'Look at it'], high: ['bad', 'High risk'], none: ['mute', 'No risk level'] });
  D.A_RISK = { kiln10467: ['high', ['The card country and the delivery country differ', 'Many tries: paid on the fourth try, with a second card']], kiln10477: ['look', ['The buyer disputes the payment of another order, KC-10462', 'The card country and the delivery country differ']],
    matcha3126: ['look', ['A first order of unusual size: more than twice the usual order', 'The card country and the delivery country differ']],
    dar5556: ['high', ['Many tries: 4 tries with 3 cards before the bank said no', 'The name on the card is not the name of the buyer']], dar5562: ['look', ['A first order of unusual size', 'The card country and the delivery country differ']] };
  D.aRiskOn = function (S, sid) { S = S || D._S || {}; return ((S.cfg || {})[sid] || {}).riskHold !== false; };
  // open: someone still has to look at it. held: it cannot be packed before that (a high risk, where the store setting says so).
  D.aRisk = function (o, S) { S = S || D._S || {}; var s = D.store(o.store); var via = !o.aTest && ['card', 'apple', 'paypal'].indexOf(o.method) >= 0 && o.pay !== 'pending';
    var x = via ? (D.A_RISK[o.id] || ['low', []]) : ['none', []]; var ans = (S.aRisk || {})[o.id] || ''; var on = D.aRiskOn(S, o.store);
    var paid = o.pay === 'paid' || o.pay === 'partial'; var before = o.ful === 'new' || o.ful === 'hold'; var marked = x[0] === 'high' || x[0] === 'look'; var open = marked && !ans && paid && before;
    return { level: x[0], pill: D.ARISK[x[0]], reasons: x[1], ans: ans, on: on, marked: marked, open: open, held: open && x[0] === 'high' && on, by: o.method === 'paypal' ? 'PayPal' : s.provider.split(' and ')[0] }; };

  // Pickup at the shop: no label and no courier. Only where the store allows it (Shipping holds the places). Sample orders: free delivery, a buyer of the same country, not packed yet.
  D.A_PICK = ['kiln10481', 'matcha3127', 'dar5564'];
  D.aPickOn = function (S, sid) { S = S || D._S || {}; return ((S.cfg || {})[sid] || {}).pickup !== false; };
  D.aPickup = function (o, S) { if (!o || o.aTest || !D.aPickOn(S, o.store)) { return false; } return o.aPick === true || (o.aPick === undefined && D.A_PICK.indexOf(o.id) >= 0); };

  // Test orders: paid in the test mode of the provider. They are in no list of orders and in no number: only the view "Test orders" shows them.
  var cust0 = D.cust; /* the buyer of a test order: one per store, at the store's own place, in no list of customers */
  D.cust = function (id) { var m = /^tester:(.+)$/.exec(String(id)); if (!m) { return cust0(id); } var s = D.store(m[1]); return { id: id, store: s.id, name: 'Tester', email: 'tester@example.com', street: 'A test address', city: s.city, region: '', zip: '', cc: s.home, country: String(s.country).replace(/^the /, ''), rate: s.incl ? s.rate : 0, since: 1, local: '' }; };
  D.A_TESTS = [mk(D.store('kiln'), 'T0003', ['tester:kiln', [['mug', 0, 1], ['cups', 1, 1]], 'paid', 'new', 38, 'card'], 38), mk(D.store('dar'), 'T0001', ['tester:dar', [['blend', 0, 1]], 'paid', 'delivered', 2900, 'card'], 2900)];
  D.aTests = function (H) { var ov = (H.S && H.S.ord) || {}; var ids = H.sim.ids;
    return D.A_TESTS.filter(function (o) { return ids.indexOf(o.store) >= 0; }).map(function (o) { var x = Object.assign({}, o, ov[o.id] || {}); x.pay = x.pay || o.pay0; x.ful = x.ful || o.ful0; x.refunded = x.refunded === undefined ? o.refunded0 : x.refunded; x.ago = o.ago0 + (H.T || 0) / 60; x.at = o.ago0; x.fresh = false; x.aTest = true; return x; }); };
  // The order a board shows: a test order by its id, or the order as every board finds it.
  D.aOrder = function (id, H) { return D.aTests(H).filter(function (o) { return o.id === id; })[0] || D.order(id, H.sim); };

  // The ways an order can be delivered to its buyer, for "Change this order": the rates of the store for that country, and pickup where it is allowed.
  D.aWays = function (o, S) { var s = D.store(o.store); var c = D.cust(o.cust); var home = c.cc === s.home;
    var list = D.SHIP[s.id].filter(function (r) { return home ? r[2] === 'home' : (r[2] === c.cc || r[2] === '*'); }).map(function (r) { return [r[0], r[1] + ' · ' + r[5]]; });
    if (!list.some(function (r) { return r[0] === o.shipId; }) && o.shipId !== 'pickup') { list.unshift([o.shipId, o.shipName + ' · ' + o.eta]); }
    if (home && D.aPickOn(S, o.store)) { list.push(['pickup', 'Pickup at the shop in ' + s.city + ' · no delivery price']); } return list; };
  D.aWay = function (o, S) { return D.aPickup(o, S) ? 'pickup' : o.shipId; };
  // The order with other lines or another way of delivery: the same sums as the checkout makes (coupon, free delivery from a subtotal, tax, fees).
  D.aCalc = function (o, lines, way) { var s = D.store(o.store); var cur = o.cur; var sum = function (f) { return lines.reduce(function (a, l) { return a + f(l); }, 0); };
    var sub = rc(sum(function (l) { return l.total; }), cur); var items = sum(function (l) { return l.qty; }); var grams = sum(function (l) { return l.grams; });
    var cp = o.coupon ? D.COUPONS[o.coupon] : null; var disc = cp ? rc(sub * cp.off / 100, cur) : 0; var pick = way === 'pickup'; var r = D.SHIP[s.id].filter(function (x) { return x[0] === way; })[0];
    var free = pick || !r ? (pick || o.shipFree) : (r[4] > 0 && sub - disc >= r[4]); var ship = pick ? 0 : (!r ? o.ship : (free ? 0 : r[3] + (r[6] ? r[6] * Math.max(0, Math.ceil(grams / 1000) - 1) : 0)));
    var goods = sub - disc + ship; var tax = o.incl ? rc(goods - goods / (1 + o.taxRate / 100), cur) : rc((sub - disc) * o.taxRate / 100, cur); var total = o.incl ? rc(goods, cur) : rc(goods + tax, cur);
    var byHand = o.method === 'cod' || o.method === 'bank' || o.method === 'cash'; var fee = byHand ? 0 : rc(total * s.feePct / 100 + s.feeFix, cur); var pfee = byHand ? 0 : rc(total * D.PLANS[s.plan].fee / 100, cur);
    return { lines: lines, items: items, grams: grams, sub: sub, disc: disc, ship: ship, shipId: pick ? 'pickup' : (r ? r[0] : o.shipId), shipName: pick ? 'Pickup at the shop' : (r ? r[1] : o.shipName), shipFree: !!free, eta: pick ? 'when it is ready' : (r ? r[5] : o.eta),
      tax: tax, total: total, fee: fee, pfee: pfee, net: rc(total - tax - fee, cur), usd: total * D.CUR[cur].usd, aPick: pick }; };

  // The documents of an order: its invoice and one numbered credit note for each refund. ret: the return of this order, if it has one.
  D.aDocs = function (o, S, ret) { var cur = o.cur; var ov = ((S && S.ord) || {})[o.id] || {}; var made = ov.aCn || []; var docs = []; var notes = [];
    var moneyIn = ['paid', 'partial', 'refunded', 'disputed', 'cod'].indexOf(o.pay) >= 0; if (o.aTest) { return []; }
    if (o.refunded0 > 0) { notes.push({ amt: o.refunded0, when: D.ago(o.ago * 0.15), why: 'A refund' }); }
    made.forEach(function (n) { notes.push({ amt: n.amt, when: D.ago((Date.now() - n.at) / 60000), why: n.why || 'A refund' }); });
    if (ret && ret.state === 'refunded' && !made.length && !(o.refunded0 > 0)) { var rx = ret.info ? D.aRet(ret, S, Object.assign({}, D.RET_RULES, (S && S.retRules) || {})) : null; /* store credit for a return writes no refund on the order: its note is the credit that was given */
      notes.push({ amt: rx ? rx.total : (Number(ret.amount) || 0), when: 'just now', why: rx && rx.paid === 'credit' ? 'Store credit for the return' : 'The return' }); }
    var back = made.filter(function (n) { return n.changed; }).reduce(function (a, n) { return a + n.amt; }, 0);
    if (moneyIn) { docs.push({ kind: 'Invoice', no: o.no.replace('-', '-INV-'), amt: rc(o.total + back, cur), when: D.date(o.at), note: 'What the buyer paid for', isNote: false }); }
    notes.forEach(function (n, i) { docs.push({ kind: 'Credit note', no: o.no.replace('-', '-CN-') + '-' + (i + 1), amt: n.amt, when: n.when, note: n.why, isNote: true }); });
    return docs; };

  // A return as the buyer asked for it on their order page: how it comes back and how the money goes back.
  D.ABACK = { label: 'A return label by email', shop: 'Brings it to the shop', keep: 'Keeps it, nothing comes back' };
  D.A_RET = { rt3: 'shop' };
  // wants and back as they are now (the admin can change both while the return is open), and the money that follows from them.
  D.aRet = function (r, S, rules) { S = S || {}; rules = rules || {}; var meta = (S.rtMeta || {})[r.id] || {}; var wants = meta.wants || r.info.wants; var shopOk = rules.shop !== false && D.aPickOn(S, r.store);
    var back0 = r.info.keep ? 'keep' : (D.A_RET[r.id] || 'label'); var back = meta.back || back0; if (back === 'shop' && !shopOk) { back = 'label'; }
    var faulty = r.info.cat === 'damaged' || r.info.cat === 'faulty'; var post = back !== 'label' || rules.pays === 'store' || faulty ? 0 : ({ USD: 6, JPY: 700, AED: 20 })[r.cur];
    var first = faulty ? r.o.ship : 0; var total = wants === 'swap' ? 0 : rc(r.amount - post + first, r.cur);
    return { wants: wants, asked: r.info.wants, back: back, back0: back0, shopOk: shopOk, faulty: faulty, post: post, first: first, total: total, paid: meta.paid || '', credit: (S.credit || {})[r.cust ? r.cust.id : ''] || 0 }; };
  // The next step of a return: [text of the button, icon, short text for a row of the list].
  D.aRetNext = function (r, S, rules) { var x = D.aRet(r, S, rules);
    return { requested: ['Approve', 'check', 'Approve'], approved: ['It came back', 'box', 'It came back'],
      received: x.wants === 'swap' ? ['Send another one', 'truck', 'Send another one'] : (x.wants === 'credit' ? ['Give ' + D.fm(x.total, r.cur) + ' store credit', 'coin', 'Store credit'] : ['Refund ' + D.fm(x.total, r.cur), 'undo', 'Refund ' + D.fm(x.total, r.cur)]) }[r.state] || null; };
  // What the button does. The list of returns and the board of one return call this, so both do the same.
  D.aRetDo = function (H, r, rules) { var S = H.S; var x = D.aRet(r, S, rules); var who = r.cust ? r.cust.name : 'The buyer'; var item = r.line ? D.lineName(r.line) : 'the item'; var s = D.store(r.store);
    var r2 = Object.assign({}, r, { info: Object.assign({}, r.info, { wants: x.wants }) });
    if (r.state === 'requested' && x.back === 'keep') { return function () { var undo = D.retSet(H, r, 'received'); H.toast('Approved. ' + who + ' keeps ' + item + ', so nothing travels and no label is made. It is ready to settle.', { tone: 'ok', undo: undo }); }; }
    if (r.state === 'requested' && x.back === 'shop') { return function () { var undo = D.retSet(H, r, 'approved'); H.toast('Approved. ' + who + ' brings ' + item + ' to the shop in ' + s.city + '. No label is needed.', { tone: 'ok', undo: undo }); }; }
    if (r.state === 'received' && x.wants === 'credit') { return H.ask({ title: 'Give ' + D.fm(x.total, r.cur) + ' as store credit?', text: who + ' gets it on their account and pays with it at a next order. No money leaves the store. A credit note is made and the buyer gets an email by the CMS mailer. This cannot be taken back.', ok: 'Give store credit',
      then: function () { var now = H.now(); var cr = {}; cr[r.cust.id] = rc(((now.credit || {})[r.cust.id] || 0) + x.total, r.cur); var rt = {}; rt[r.id] = 'refunded'; var mm = {}; mm[r.id] = Object.assign({}, (now.rtMeta || {})[r.id] || {}, { paid: 'credit' });
        H.put({ rt: rt, credit: cr, rtMeta: mm }); H.toast(D.fm(x.total, r.cur) + ' is store credit of ' + who + ' now. It shows on their customer page. The credit note and the email cannot be taken back.', { tone: 'ok' }); } }); }
    if (r.state === 'received' && x.wants === 'money') { return H.ask({ title: 'Refund ' + D.fm(x.total, r.cur) + '?', text: 'The money goes back the way it was paid. A credit note is made and the buyer gets an email by the CMS mailer. This cannot be taken back.', ok: 'Refund',
      then: function () { D.retSet(H, r, 'refunded', { amount: x.total }); H.toast(D.fm(x.total, r.cur) + ' is on its way back to ' + who + '. A refund cannot be taken back. A new charge is a new order.', { tone: 'ok' }); } }); }
    return D.retDo(H, r2, rules); };

  // Every list of orders says the same about a pickup order: nothing is shipped, it is got ready and handed over. D.aFul is the pill of the step of an order on any board.
  D.aFul = function (o, S) { var base = D.FUL[o.ful] || D.FUL.none; if (D.aPickup(o, S || D._S || {}) && (o.pay === 'paid' || o.pay === 'partial' || o.pay === 'cod')) { return ({ 'new': D.pill('warn', 'To get ready'), packed: D.pill('info', 'Ready for pickup'), delivered: D.pill('ok', 'Handed over') })[o.ful] || base; } return base; };
  (function () { var base = D.orderRow; D.orderRow = function (o, H) { var r = base(o, H); var S = H.S || {};
    if (D.aPickup(o, S) && (o.pay === 'paid' || o.pay === 'partial' || o.pay === 'cod')) { r.ful = D.aFul(o, S); }
    return r; }; }());
  // The pill of a return, the same on every board: a return that comes to the shop, and one settled with store credit, say so.
  D.aRetPill = function (r, S, rules) { var x = D.aRet(r, S, rules); return r.state === 'approved' && x.back === 'shop' ? D.pill('info', 'Approved, to the shop') : (r.state === 'refunded' && x.paid === 'credit' ? D.pill('ok', 'Store credit') : (D.RSTATE[r.state] || D.RSTATE.requested)); };
