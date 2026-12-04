  // Extend, three boards: Order flow, Rules and Custom fields. Only what these three boards show lives here.
  // The steps, the rules and the plugins themselves are in extend.js and are read through D.flowNow, D.builtRules, D.rulesNow and D.plugOn.
  var chash = function (s) { var h = 7; s = String(s); for (var i = 0; i < s.length; i++) { h = (h * 31 + s.charCodeAt(i)) % 9973; } return h; };
  var lowFirst = function (t) { t = String(t); return t.charAt(0).toLowerCase() + t.slice(1); };

  // Order flow. Hours an order really took to reach each step in the last 30 days: sample numbers, steady, one row for each store.
  // A step the store added has no history yet.
  D.FLOW_REAL = { kiln: { placed: 0, paid: 0.1, picked: 5.5, packed: 19, shipped: 30, delivered: 82 }, matcha: { placed: 0, paid: 0.6, packed: 14, shipped: 9, delivered: 38 }, dar: { placed: 0, paid: 1.6, packed: 6, shipped: 21, delivered: 26 } };
  // Does the buyer see the step on the tracking page? A setting of the store (cfg 'track:<step>'); this is where it starts.
  D.FLOW_SEEN = { placed: true, paid: true, picked: false, packed: true, shipped: true, delivered: true };
  D.flowSeen = function (S, sid, step) { return !!D.cfg(S, sid, 'track:' + step.id, !!D.FLOW_SEEN[step.id]); };
  D.hrsText = function (h) { return h < 1 ? Math.round(h * 60) + ' min' : (h < 48 ? (Math.round(h * 10) / 10) + ' h' : D.many(Math.round(h / 2.4) / 10, 'day')); };
  // Each step with the time it really takes against its target. real is null when no order went through the step yet.
  D.flowTimes = function (steps, sid) { var R = D.FLOW_REAL[sid] || {};
    var rows = steps.map(function (s) { var real = s.own || R[s.id] === undefined ? null : R[s.id]; var over = real !== null && s.hrs > 0 && real > s.hrs;
      return { id: s.id, k: s.k, real: real, hrs: s.hrs, over: over, ratio: real !== null && s.hrs > 0 ? real / s.hrs : 0 }; });
    var late = rows.filter(function (r) { return r.over; }).sort(function (a, b) { return b.ratio - a.ratio; });
    var timed = rows.filter(function (r) { return r.real !== null; });
    return { rows: rows, late: late, slow: late[0] || null, longest: timed.slice().sort(function (a, b) { return b.real - a.real; })[0] || null,
      total: timed.reduce(function (a, r) { return a + r.real; }, 0), target: rows.reduce(function (a, r) { return a + r.hrs; }, 0) }; };

  // Rules. The parts a custom rule is made of on the Rules board: what it looks at, how it compares, the kind of value, a sample value.
  // A plugin adds its own parts through the slot commerce:rules:parts.
  D.RULE_PARTS = [['Order total', ['is over', 'is under'], 'money', ''], ['Way to pay', ['is', 'is not'], 'text', 'Cash on delivery'], ['A product', ['is tagged', 'is in the collection'], 'text', 'fragile'], ['Buyer', ['has no order yet', 'is tagged'], 'text', 'Studio'],
    ['Orders of the buyer', ['is over', 'is under'], 'num', ''], ['Days on the road', ['is over'], 'num', ''], ['Delivery country', ['is', 'is not'], 'text', 'Germany'], ['Order', ['has a note'], 'none', '']];
  D.RULE_NOVAL = ['has no order yet', 'has a note'];
  D.rulePart = function (what) { return D.RULE_PARTS.filter(function (p) { return p[0] === what; })[0] || D.RULE_PARTS[0]; };
  D.RULE_DO = ['Hold the order', 'Tell the team in the notification centre', 'Email the buyer', 'Add a note to the packing slip', 'Add a tag to the buyer', 'Add a task for the support team', 'Put the order first in the list to pack', 'Start a workflow you pick in Mishka Automation'];
  // Templates of the Rules board: id, name, icon, when, what, how, value (a number is a multiple of the usual order of the store when the rule is about money), what to do, why
  D.RULE_TPL = [['thank', 'Thank a large order', 'spark', 'order.delivered', 'Order total', 'is over', 3, 'Email the buyer', 'A short thank you after a big parcel arrived.'],
    ['small', 'Send small orders first', 'bolt', 'order.paid', 'Order total', 'is under', 0.5, 'Put the order first in the list to pack', 'Small parcels are quick, so the list gets short fast.'],
    ['abroad', 'Customs form for parcels abroad', 'globe', 'order.paid', 'Delivery country', 'is not', 'home', 'Add a note to the packing slip', 'Reminds the packer to add the customs form.'],
    ['first', 'Mark a first order', 'user', 'order.placed', 'Buyer', 'has no order yet', '', 'Add a tag to the buyer', 'A tag an email or a discount can find later.'],
    ['loyal', 'Mark a buyer who comes back', 'star', 'order.delivered', 'Orders of the buyer', 'is over', 3, 'Add a tag to the buyer', 'Your best buyers, tagged without anyone looking.'],
    ['slow', 'Say sorry for a slow parcel', 'clock', 'order.shipped', 'Days on the road', 'is over', 7, 'Email the buyer', 'An email before the buyer has to ask where it is.'],
    ['cash', 'Call before sending a cash order', 'phone', 'order.placed', 'Way to pay', 'is', 'Cash on delivery', 'Add a task for the support team', 'Fewer parcels that come back unpaid.'],
    ['note', 'Tell the team about a note', 'chat', 'order.placed', 'Order', 'has a note', '', 'Tell the team in the notification centre', 'A wish of the buyer is seen before the parcel is packed.']];
  // One line for each built-in rule (the ids of D.RULE_SRC), so the Rules board says what a switch does without opening its own board.
  D.RULE_NOTE = { autoCapture: 'Off only holds the card, and charges it when the parcel leaves.', autoCancel: 'After the days set in Settings. The stock goes back on the shelf.', autoArchive: 'It leaves the lists and stays in search and reports.', invoice: 'A PDF with the legal name, sent with the confirmation.',
    holdCart: 'For the minutes set in Settings, from the first step of the checkout.', backorder: 'For the whole store. One product can still allow it on its own page.', hideOut: 'Off shows it as sold out, with a "Tell me" button.', lowWarn: 'Through the notification centre of the CMS.',
    mail: 'Goes out when the parcel is handed to the courier.', slip: 'One print for the packer, with no second press.', sign: 'Costs more postage. The courier hands it only to a person.',
    r1: 'The first email to a cart that has an address.', r2: 'The code is the one set on the Carts page.', r3: 'One more try, for carts that are still open.', restock: 'When it came back and was not faulty or damaged.', auto: 'Inside the days of the return rules, with a reason given.' };
  D.niceAmt = function (n) { if (!(n > 0)) { return 0; } var p = Math.pow(10, Math.floor(Math.log(n) / Math.LN10)); return Math.round(n / p) * p; };
  // An amount that a few real orders of the store pass: the third largest total rounded down (over), or the third smallest rounded up (under).
  D.fitAmt = function (orders, over, aov) { var tot = orders.map(function (o) { return o.total; }).sort(function (a, b) { return over ? b - a : a - b; }); var x = tot[Math.min(2, tot.length - 1)];
    if (!(x > 0)) { return D.niceAmt(aov * (over ? 3 : 0.5)); } var step = Math.pow(10, Math.floor(Math.log(x) / Math.LN10)) / 2; return over ? Math.max(step, Math.floor(x / step) * step) : Math.ceil(x / step) * step + (x % step === 0 ? step : 0); };
  // Templates of the Rules board, with amounts read from the orders of the store (orders), so each template fits a few of them.
  D.ruleTpls = function (s, orders) { orders = orders || []; return D.RULE_TPL.map(function (t) { var money = D.rulePart(t[4])[2] === 'money'; var ev = D.RULE_EVENT[t[3]]; var pool = ev ? orders.filter(ev[0]) : orders;
    return { id: t[0], name: t[1], icon: t[2], when: t[3], what: t[4], how: t[5], val: money ? D.fitAmt(pool, t[5] === 'is over', s.aov) : (t[6] === 'home' ? String(s.country).replace(/^the /, '') : t[6]), then: t[7], why: t[8] }; }); };
  // One condition as words, with money in the currency of the store.
  D.ruleIf = function (c, cur) { var v = c[2]; var none = v === '' || v === undefined || v === null; var money = c[0] === 'Order total' && !none && !isNaN(Number(v)); return c[0] + ' ' + c[1] + (none ? '' : ' ' + (money ? D.fm(Number(v), cur) : v)); };
  // A rule as the three parts of a sentence: when ..., if ..., then ...
  D.ruleSay = function (r, cur) { var e = D.EVENTS_OUT.filter(function (x) { return x[0] === r.when; })[0];
    return { when: lowFirst(e ? e[1] : r.when), ifs: r.ifs.map(function (c) { return lowFirst(D.ruleIf(c, cur)); }).join(' and '), then: r.then.map(lowFirst).join(' and ') }; };
  // The orders an event happened to: a rule is only checked on those. why: what the others lack, said in plain words.
  D.RULE_EVENT = { 'order.placed': [function () { return true; }, ''], 'order.paid': [function (o) { return ['paid', 'partial', 'disputed'].indexOf(o.pay) >= 0 || (o.pay === 'cod' && ['delivered', 'returned'].indexOf(o.ful) >= 0); }, 'the money has not arrived for them'],
    'order.step_changed': [function (o) { return o.ful !== 'none'; }, 'they did not reach a step yet'], 'order.shipped': [function (o) { return ['shipped', 'part', 'delivered', 'returned'].indexOf(o.ful) >= 0; }, 'they have not left yet'],
    'order.delivered': [function (o) { return ['delivered', 'returned'].indexOf(o.ful) >= 0; }, 'they have not arrived yet'], 'order.cancelled': [function (o) { return o.pay === 'canceled'; }, 'they were not cancelled'],
    'refund.created': [function (o) { return o.pay === 'refunded' || o.pay === 'partial'; }, 'no money went back on them'] };
  // The products a tag or a collection of the rules stands for, by the start of their SKU.
  D.RULE_SKU = { fragile: ['KC-MUG', 'KC-BWL', 'KC-VAS', 'KC-PLT', 'KC-TPT', 'KC-PLA', 'KC-DRP', 'MD-CWN', 'DB-FNJ', 'DB-DLH'], 'fresh matcha': ['MD-MAT', 'MD-SET'], 'roast to order': ['DB-ESP', 'DB-GUJ', 'DB-HRZ'] };
  // One condition as a test of an order, or null when the order does not carry what it looks at. rows: the buyers (D.custRows), for a condition about the buyer.
  D.ruleTest = function (c, orders, rows) { var n = Number(c[2]); var v = String(c[2] || '').toLowerCase(); var row = function (o) { return (rows || []).filter(function (r) { return r.id === o.cust; })[0]; };
    if (c[0] === 'Order total' && (c[1] === 'is over' || c[1] === 'is under') && c[2] !== '' && !isNaN(n)) { return { total: true, f: function (o, amt) { var a = amt === undefined ? n : amt; return c[1] === 'is over' ? o.total > a : o.total < a; } }; }
    if (c[0] === 'Way to pay') { return { f: function (o) { var same = String(D.METHOD[o.method] || '').toLowerCase() === v; return c[1] === 'is not' ? !same : same; } }; }
    if (c[0] === 'A product') { var pre = D.RULE_SKU[v] || []; return { f: function (o) { return o.lines.some(function (l) { return pre.some(function (p) { return l.sku.indexOf(p) === 0; }); }); } }; }
    if (c[0] === 'Order' && c[1] === 'has a note') { return { f: function (o) { return !!o.gift; } }; }
    if (c[0] === 'Delivery country') { return { f: function (o) { var same = String(D.cust(o.cust).country || '').toLowerCase() === v.replace(/^the /, ''); return c[1] === 'is not' ? !same : same; } }; }
    if (c[0] === 'Days on the road' && !isNaN(n)) { return { f: function (o) { if (['shipped', 'part', 'delivered', 'returned'].indexOf(o.ful) < 0) { return false; } var on = D.shippedAgo(o) - (['delivered', 'returned'].indexOf(o.ful) >= 0 ? D.deliveredAgo(o) : 0); return on / 1440 > n; } }; }
    if (!rows) { return null; }
    if (c[0] === 'Orders of the buyer' && !isNaN(n)) { return { f: function (o) { var r = row(o); return !!r && (c[1] === 'is under' ? r.n < n : r.n > n); } }; }
    if (c[0] === 'Buyer' && c[1] === 'is tagged') { return { f: function (o) { var r = row(o); return !!r && r.tags.some(function (x) { return String(x).toLowerCase() === v; }); } }; }
    if (c[0] === 'Buyer' && c[1] === 'has no order yet') { var good = function (o) { return ['paid', 'cod', 'partial', 'disputed'].indexOf(o.pay) >= 0; };
      return { f: function (o) { var r = row(o); var mine = orders.filter(function (x) { return x.cust === o.cust && good(x); }); return !!r && r.n === mine.length && !mine.some(function (x) { return x.ago > o.ago; }); } }; }
    return null; };
  // On how many of these orders would the rule have run? Only the orders its event happened to count, and each condition is read from the order and its buyer.
  // left: the orders of the list the event did not happen to, and why. near: the orders that pass everything but the total, so a rule about the total can be tried with another amount.
  D.ruleTry = function (r, orders, rows) { var ev = D.RULE_EVENT[r.when]; var can = r.ifs.length > 0 && !!ev; var blind = ev ? '' : 'an event that is not about an order';
    var tests = r.ifs.map(function (c) { var x = D.ruleTest(c, orders, rows); if (!x) { can = false; blind = blind || lowFirst(c[0]); } return x; }).filter(Boolean);
    var pool = ev ? orders.filter(ev[0]) : [];
    var near = pool.filter(function (o) { return tests.every(function (t) { return t.total || t.f(o); }); });
    var at = function (amt) { return near.filter(function (o) { return tests.every(function (t) { return !t.total || t.f(o, amt); }); }); };
    var tot = r.ifs.filter(function (c) { return c[0] === 'Order total'; })[0]; var hits = can ? at().sort(function (a, b) { return a.ago - b.ago; }) : [];
    return { can: can, blind: blind, of: pool.length, all: orders.length, left: orders.length - pool.length, why: ev ? ev[1] : '', hits: hits, n: hits.length, near: near, at: at, total: tot ? Number(tot[2]) : 0, over: tot ? tot[1] === 'is over' : true, hasTotal: !!tot && tests.some(function (t) { return t.total; }) }; };
  // The last orders a rule ran on: only orders of the list that its event happened to and that fit every condition, the newest first, never more than it ran.
  // ran: the runs of 30 days, at least the ones listed. last: minutes since the newest one. older: runs on orders older than the list holds.
  D.ruleRuns = function (r, orders, rows) { var t = D.ruleTry(r, orders, rows); var list = r.ran && t.can ? t.hits.slice(0, Math.min(5, r.ran)) : [];
    var ran = r.ran ? Math.max(r.ran, t.n) : 0; return { list: list, ran: ran, shown: Math.min(t.n, ran), older: ran - Math.min(t.n, ran), last: t.can && t.n && r.ran ? t.hits[0].ago : r.last, can: t.can, blind: t.blind, t: t }; };

  // Custom fields: extra fields a store adds to its records. What an admin changes lives in the shared store:
  // fld {'store:id': {name, shows, need, tr, choices, gone}}, newFlds {store: [a row as below, with true at the end]}, fldOrder {'store:record': [ids]}.
  // record: id, name of the tab, one, many, icon
  D.FIELD_RECS = [['product', 'Products', 'product', 'products', 'box'], ['variant', 'Variants', 'variant', 'variants', 'layers'], ['order', 'Orders', 'order', 'orders', 'receipt'], ['buyer', 'Buyers', 'buyer', 'buyers', 'user'], ['collection', 'Collections', 'collection', 'collections', 'folder']];
  D.FIELD_KINDS = [['text', 'Text', 'doc', 'Words, on one line or a few'], ['number', 'Number', 'hash', 'Whole or with decimals'], ['bool', 'Yes or no', 'check', 'A switch'], ['date', 'Date', 'cal', 'A day from a calendar'], ['choice', 'Choice', 'list', 'One of a list you write'], ['link', 'Link', 'link', 'A web address'], ['file', 'File', 'file', 'A PDF or a picture from the media of the CMS']];
  D.fieldKind = function (id) { return D.FIELD_KINDS.filter(function (k) { return k[0] === id; })[0] || D.FIELD_KINDS[0]; };
  // Where a field shows. The editor and the page of the shop are named after the record.
  D.FIELD_SHOWS = ['editor', 'shop', 'mail', 'filter', 'api'];
  D.FIELD_PLACE = { editor: { product: 'Product editor', variant: 'Product editor', order: 'Order page', buyer: 'Buyer page', collection: 'Collection editor' }, shop: { product: 'Shop page', variant: 'Shop page', order: 'Checkout', buyer: 'Account page', collection: 'Collection page' }, mail: 'Emails', filter: 'Filters', api: 'API' };
  D.fieldPlace = function (place, rec) { var p = D.FIELD_PLACE[place]; return typeof p === 'string' ? p : (p ? p[rec] || p.product : place); };
  // id, record, name, key, kind, where it shows, the plugin that added it ('' is the store), translated, share of records with a value, choices, needed, a sample value (a number for a date: minutes ago)
  D.CFIELDS = {
    kiln: [['glaze', 'product', 'Glaze', 'custom.glaze', 'choice', ['editor', 'shop', 'filter', 'api'], '', true, 1, ['Oat', 'Moss', 'Ink', 'Clay'], true, 'Oat'],
      ['dish', 'product', 'Dishwasher safe', 'custom.dishwasher_safe', 'bool', ['editor', 'shop', 'filter', 'api'], '', false, 0.8, [], false, 'Yes'],
      ['care', 'product', 'Care note', 'custom.care_note', 'text', ['editor', 'shop', 'mail', 'api'], '', true, 0.7, [], false, 'Warm water and a soft sponge. No sudden heat.'],
      ['sheet', 'product', 'Care sheet', 'custom.care_sheet', 'file', ['editor', 'shop', 'api'], '', false, 0.3, [], false, 'care-stoneware.pdf'],
      ['batch', 'variant', 'Kiln batch', 'custom.batch', 'text', ['editor', 'api'], '', false, 0.85, [], false, 'B-2611'],
      ['fired', 'variant', 'Fired on', 'custom.fired_on', 'date', ['editor', 'shop', 'api'], '', false, 0.85, [], false, 8640],
      ['po', 'order', 'Studio order number', 'custom.po_number', 'text', ['editor', 'mail', 'filter', 'api'], '', false, 0.04, [], false, 'PO-2291'],
      ['studio', 'buyer', 'Studio name', 'custom.studio', 'text', ['editor', 'filter', 'api'], '', false, 0.03, [], false, 'Studio Marchetti'],
      ['trade', 'buyer', 'Trade buyer', 'custom.trade', 'bool', ['editor', 'filter', 'api'], '', false, 0.03, [], false, 'Yes'],
      ['season', 'collection', 'Season', 'custom.season', 'choice', ['editor', 'shop', 'api'], '', true, 0.5, ['Spring', 'Summer', 'Autumn', 'Winter'], false, 'Winter']],
    matcha: [['harvest', 'product', 'Harvest year', 'custom.harvest_year', 'number', ['editor', 'shop', 'filter', 'api'], '', false, 0.75, [], false, '2026'],
      ['origin', 'product', 'Origin', 'custom.origin', 'choice', ['editor', 'shop', 'filter', 'api'], '', true, 1, ['Uji', 'Yame', 'Nishio', 'Kagoshima'], true, 'Uji'],
      ['grade', 'product', 'Grade', 'custom.grade', 'choice', ['editor', 'shop', 'filter', 'api'], '', true, 0, ['Ceremonial', 'Premium', 'Culinary'], false, 'Ceremonial'],
      ['temp', 'product', 'Water temperature', 'custom.water_temp', 'number', ['editor', 'shop', 'api'], '', false, 0.6, [], false, '70'],
      ['best', 'variant', 'Best before', 'custom.best_before', 'date', ['editor', 'shop', 'mail', 'api'], '', false, 0.9, [], false, -259200],
      ['noshi', 'order', 'Noshi wrapping', 'custom.noshi', 'bool', ['editor', 'shop', 'mail', 'api'], '', false, 0.12, [], false, 'Yes'],
      ['club', 'buyer', 'Tea club since', 'custom.tea_club_since', 'date', ['editor', 'filter', 'api'], '', false, 0.08, [], false, 201600],
      ['season', 'collection', 'Season', 'custom.season', 'choice', ['editor', 'shop', 'api'], '', true, 0.5, ['Shincha', 'Summer', 'Autumn', 'Winter'], false, 'Shincha']],
    dar: [['roast', 'product', 'Roast level', 'custom.roast_level', 'choice', ['editor', 'shop', 'filter', 'api'], '', true, 0, ['Light', 'Medium', 'Dark'], false, 'Light'],
      ['origin', 'product', 'Origin', 'custom.origin', 'choice', ['editor', 'shop', 'filter', 'api'], '', true, 0, ['Ethiopia', 'Yemen', 'Colombia', 'Blend'], false, 'Ethiopia'],
      ['notes', 'product', 'Tasting notes', 'custom.tasting_notes', 'text', ['editor', 'shop', 'mail', 'api'], '', true, 0.67, [], false, 'Jasmine, peach, black tea'],
      ['alt', 'product', 'Altitude in metres', 'custom.altitude_m', 'number', ['editor', 'shop', 'api'], '', false, 0.5, [], false, '2100'],
      ['roasted', 'variant', 'Roast date', 'custom.roast_date', 'date', ['editor', 'shop', 'mail', 'api'], '', false, 0.8, [], false, 4320],
      ['window', 'order', 'Delivery window', 'custom.delivery_window', 'choice', ['editor', 'shop', 'mail', 'filter', 'api'], '', true, 0.4, ['Morning', 'Afternoon', 'Evening'], false, 'Evening'],
      ['cafe', 'buyer', 'Cafe name', 'custom.cafe', 'text', ['editor', 'filter', 'api'], '', false, 0.05, [], false, 'Qahwa Corner'],
      ['licence', 'buyer', 'Trade licence', 'custom.trade_licence', 'file', ['editor', 'api'], '', false, 0.04, [], false, 'licence-2026.pdf'],
      ['banner', 'collection', 'Banner line', 'custom.banner_line', 'text', ['editor', 'shop', 'api'], '', true, 0.5, [], false, 'Roasted this week']] };
  // The field of the plugin Gift notes: on the orders of a store only while the plugin is on there.
  D.CFIELD_GIFT = ['gift', 'order', 'Gift note', 'gifts.note', 'text', ['editor', 'shop', 'mail', 'api'], 'gifts', false, 0.06, [], false, 'Happy birthday, Dad. See you in June.'];
  D.cfieldsNow = function (S, sid) { S = S || {}; var ch = S.fld || {}; var ord = S.fldOrder || {};
    var base = (D.plugOn(S, sid, 'gifts') ? [D.CFIELD_GIFT] : []).concat(D.CFIELDS[sid] || []).concat((S.newFlds || {})[sid] || []);
    var all = base.filter(function (r) { return !(ch[sid + ':' + r[0]] || {}).gone; }).map(function (r) { var x = ch[sid + ':' + r[0]] || {};
      return { id: r[0], rec: r[1], name: x.name || r[2], name0: r[2], key: r[3], kind: r[4], shows: x.shows || r[5], by: r[6] || '', plug: r[6] ? D.plug(r[6]) : null, tr: x.tr === undefined ? !!r[7] : !!x.tr, fill: r[8] || 0, choices: x.choices || r[9] || [], need: x.need === undefined ? !!r[10] : !!x.need,
        eg: r[4] === 'date' && typeof r[11] === 'number' ? D.date(r[11]) : String(r[11] || ''), made: !!r[12], store: sid }; });
    var out = []; D.FIELD_RECS.forEach(function (R) { var o = ord[sid + ':' + R[0]] || []; var mine = all.filter(function (f) { return f.rec === R[0]; }).map(function (f, i) { return { f: f, at: o.indexOf(f.id) < 0 ? 900 + i : o.indexOf(f.id) }; });
      mine.sort(function (a, b) { return a.at - b.at; }); out = out.concat(mine.map(function (x) { return x.f; })); });
    return out; };
  // The value of a field on a real product, or on one of its variants: read from the product where it can be, steady otherwise. '' is no value.
  // Sample values that must agree with a record the product picks (the origin of a tea is the farm of its record), by store and field id.
  D.CFIELD_FIX = { matcha: { origin: { matcha: 'Uji', starter: 'Uji', sencha: 'Yame', hojicha: 'Yame' } } };
  // Files of the media of the CMS a field of the kind File can pick (a sample of the media library).
  D.CFIELD_MEDIA = ['care-stoneware.pdf', 'size-chart.pdf', 'studio-photo.jpg', 'licence-2026.pdf'];
  // What is wrong with a value of a custom field, or '' when it is fine. The editor and the imports use the same words.
  D.cfieldCheck = function (f, val) { var t = String(val === undefined || val === null ? '' : val).trim(); var nm = f.name;
    if (!t) { return f.need && f.kind !== 'bool' ? nm + ' is needed: give it a value.' : ''; }
    if (f.kind === 'number') { var n = Number(t); return isNaN(n) || n < 0 || n > 9999999 || Math.abs(Math.round(n * 100) - n * 100) > 1e-6 ? nm + ' needs a number from 0 to 9,999,999, with two decimals at most.' : ''; }
    if (f.kind === 'date') { var dc = D.discDayCheck(t); return dc ? nm + ': ' + dc.charAt(0).toLowerCase() + dc.slice(1) : ''; }
    if (f.kind === 'link') { return t.length > 200 ? nm + ' has ' + t.length + ' characters. 200 at most.' : (/^https:\/\/[^\s.]+\.[^\s]+$/.test(t) ? '' : nm + ' needs a web address that starts with https://, such as https://example.com.'); }
    if (f.kind === 'choice') { return f.choices.indexOf(t) < 0 ? nm + ' is one of ' + f.choices.join(', ') + '.' : ''; }
    if (f.kind === 'file') { return t.length > 120 ? nm + ' has ' + t.length + ' characters. 120 at most.' : ''; }
    return t.length > 120 ? nm + ' has ' + t.length + ' characters. 120 at most.' : ''; };
  D.cfieldVal = function (f, p, v) { if (!v && p.cf && Object.prototype.hasOwnProperty.call(p.cf, f.id)) { return String(p.cf[f.id]); } var fix = ((D.CFIELD_FIX[f.store] || {})[f.id] || {})[p.id]; if (!v && fix && !f.made) { return fix; } var k = chash(f.id + ':' + (v ? v.id : p.id)) % 100; var has = !f.made && (f.need || k < f.fill * 100);
    var text = (p.name + ' ' + (p.tag || '') + ' ' + (v ? v.label : p.variants.map(function (x) { return x.label; }).join(' '))).toLowerCase();
    if (f.made) { return ''; }
    if (f.kind === 'bool') { return text.indexOf(f.name.toLowerCase()) >= 0 || has ? 'Yes' : 'No'; }
    if (f.kind === 'choice') { var hit = f.choices.filter(function (c) { return text.indexOf(String(c).toLowerCase()) >= 0; })[0]; return hit || (has && f.choices.length ? f.choices[k % f.choices.length] : ''); }
    return has ? f.eg : ''; };
  // The value of a field on an order, a buyer or a collection (id: its id): steady for that record, '' is no value.
  D.cfieldValOf = function (f, id) { var k = chash(f.id + ':' + id) % 100; if (f.made || !(f.need || k < f.fill * 100)) { return ''; } return f.kind === 'choice' && f.choices.length ? f.choices[k % f.choices.length] : f.eg; };
  // The key of a field, made from its name: letters of every script stay (small letters where the script has them), accents of Latin letters are folded
  // (ö to o, ß to ss), anything else between words becomes _, and a key never starts with a digit. n: a number for a name with no letter at all.
  D.CFIELD_KEY_RULE = 'custom. and then letters of any language, digits and _, starting with a letter, at most 40 signs. Unique in the store, across products, variants, orders, buyers and collections.';
  var FOLD = { 'ß': 'ss', 'æ': 'ae', 'œ': 'oe', 'ø': 'o', 'ł': 'l', 'đ': 'd', 'ð': 'd', 'þ': 'th', 'ı': 'i' };
  D.cfieldKey = function (name, n) { var t = String(name || '').toLowerCase().replace(/[ßæœøłđðþı]/g, function (c) { return FOLD[c]; });
    t = Array.from(t).map(function (c) { var d = c.normalize('NFD'); return /^[a-z]/.test(d) ? d.replace(/[\u0300-\u036f]/g, '') : c; }).join('').normalize('NFC');
    t = t.replace(/[^\p{L}\p{M}\p{N}]+/gu, '_').replace(/^_+|_+$/g, '').slice(0, 40).replace(/_+$/, '');
    if (/^\p{N}/u.test(t)) { t = 'f_' + t; } return 'custom.' + (t || 'field_' + (n || 1)); };
  // Why a key cannot be used ('' when it can). fields: every field of the store, but: the id of the field being changed, rec: the record of the new field.
  D.cfieldKeyBad = function (key, fields, but, rec) { var k = String(key || '').trim(); var rest = k.replace(/^custom\./, '');
    if (k.indexOf('custom.') !== 0 || !rest) { return 'A key starts with custom. and has a name after it, such as custom.glaze.'; }
    if (!/^\p{L}[\p{L}\p{M}\p{N}_]*$/u.test(rest)) { return 'After custom. a key has letters of any language, digits and _ only, and starts with a letter.'; }
    if (Array.from(rest).length > 40) { return 'A key has at most 40 signs after custom.'; }
    var hit = (fields || []).filter(function (f) { return f.id !== but && f.key === k; })[0]; var R = hit ? D.FIELD_RECS.filter(function (x) { return x[0] === hit.rec; })[0] : null;
    return hit ? 'The key ' + k + ' is used by ' + hit.name + ' on ' + (R ? R[3] : 'another record') + '. A key is unique in the store: write another one, such as ' + k + '_' + (rec && rec !== hit.rec ? rec : '2') + '.' : ''; };
  // How many records hold a value: counted on the real products and variants of the store, a steady share of its orders, buyers and collections.
  // v: sim.per[store]; cols: how many collections the store has.
  D.cfieldCount = function (f, v, cols) { var R = D.FIELD_RECS.filter(function (x) { return x[0] === f.rec; })[0] || D.FIELD_RECS[0]; var of = 0; var n = 0;
    if (f.rec === 'product') { of = v.prods.length; n = v.prods.filter(function (p) { return D.cfieldVal(f, p) !== ''; }).length; }
    else if (f.rec === 'variant') { v.prods.forEach(function (p) { p.variants.forEach(function (x) { of++; if (D.cfieldVal(f, p, x) !== '') { n++; } }); }); }
    else { of = f.rec === 'order' ? v.ordersTotal : (f.rec === 'buyer' ? v.customers : cols); n = f.made ? 0 : Math.round(of * f.fill); }
    return { n: n, of: of, one: R[2], many: R[3], word: of === 1 ? R[2] : R[3], miss: f.need ? of - n : 0 }; };
  D.cfieldSum = function (S, sid) { var f = D.cfieldsNow(S, sid); return { all: f.length, shop: f.filter(function (x) { return x.shows.indexOf('shop') >= 0; }).length, tr: f.filter(function (x) { return x.tr; }).length, plug: f.filter(function (x) { return x.by; }).length, made: f.filter(function (x) { return x.made; }).length }; };
