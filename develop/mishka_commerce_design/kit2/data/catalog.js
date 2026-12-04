  // ===== The catalogue: what the product, collection and stock boards add to the sample world =====
  D.STAT = st({ live: ['ok', 'Live'], draft: ['warn', 'Draft'], archived: ['mute', 'Archived'] });
  D.SSTATE = st({ ok: ['ok', 'In stock'], low: ['warn', 'Low'], out: ['bad', 'Sold out'] });
  // For each product: what the page says about it, days since it was added, what a unit costs as a share of its price, type, customs code, photos
  D.PMETA = {
    mug: ['Thrown by hand in Portland from speckled stoneware. The glaze breaks over the rim, so no two are alike. Safe in the dishwasher and the microwave.', 690, 0.34, 'Drinkware', '6912.00', 5],
    plates: ['Four dinner plates, 26 cm, with a low rim that keeps sauce on the plate. They stack flat and take the dishwasher.', 540, 0.38, 'Tableware', '6912.00', 4],
    dripper: ['A pour-over dripper with three ribs inside, for a slow, even brew. Fits size 02 paper filters and sits on any mug of this store.', 410, 0.33, 'Brewing', '6912.00', 4],
    bowl: ['A deep bowl of 1.1 litre for ramen, pho or a big salad. Heavy enough to stay where you put it.', 380, 0.36, 'Tableware', '6912.00', 3],
    vase: ['A bud vase with a raw clay outside and a glazed inside, so it holds water. Three sizes that look good in a row.', 300, 0.3, 'Home', '6913.90', 4],
    cups: ['Two espresso cups of 80 ml with no handle. Thick walls keep the shot warm.', 260, 0.35, 'Drinkware', '6912.00', 3],
    platter: ['An oval platter of 38 cm for the middle of the table. Each one takes a full day on the wheel.', 200, 0.4, 'Tableware', '6912.00', 2],
    teapot: ['A teapot of 800 ml with a steel strainer that lifts out. The spout does not drip.', 150, 0.42, 'Brewing', '6912.00', 4],
    seconds: ['Three pieces with a small flaw: a pinhole in the glaze, a mark from the kiln shelf. Fine to use, sold at a lower price, no returns.', 90, 0.2, 'Home', '6912.00', 1],
    incense: ['An incense holder from the new winter batch. Photos and the final price are still to come.', 6, 0.3, 'Home', '6913.90', 0],
    matcha: ['First harvest leaves from Uji, ground on stone in small lots. Bright green, sweet, with almost no bitterness.', 600, 0.45, 'Tea', '0902.10', 4],
    chasen: ['A whisk of 100 prongs, cut from one piece of bamboo. Makes a fine foam in a few seconds.', 580, 0.4, 'Teaware', '4602.11', 3],
    chawan: ['A tea bowl made by hand. The glaze runs in its own way on each one, so the photo shows the kind, not the piece.', 420, 0.5, 'Teaware', '6912.00', 5],
    sencha: ['A first flush sencha, steamed lightly. Fresh, grassy, good for every day.', 500, 0.42, 'Tea', '0902.10', 2],
    hojicha: ['Roasted green tea with a warm, nutty taste and little caffeine. Good in the evening.', 470, 0.4, 'Tea', '0902.10', 2],
    starter: ['All you need for a first bowl: 30 g of ceremonial matcha, a whisk, a bowl and a scoop, in one box.', 210, 0.48, 'Sets', '0902.10', 4],
    chashaku: ['A bamboo scoop. Two scoops are one bowl of matcha.', 400, 0.3, 'Teaware', '4602.11', 2],
    natsume: ['A tea caddy in black lacquer for the matcha you use this week.', 120, 0.5, 'Teaware', '4420.90', 3],
    guji: ['A washed coffee from Guji with notes of jasmine, peach and black tea. Roasted light, on Thursdays.', 520, 0.46, 'Coffee', '0901.21', 3],
    haraz: ['A natural coffee from the terraces of Haraz. Dried fruit, cocoa and spice. Small lots, so it sells out.', 300, 0.55, 'Coffee', '0901.21', 3],
    blend: ['The espresso we pull in our own bar: chocolate, hazelnut, a long finish. Roasted dark.', 700, 0.4, 'Coffee', '0901.21', 2],
    qahwa: ['A light roast ground with green cardamom, ready for the dallah. One bag makes about 60 cups.', 640, 0.38, 'Coffee', '0901.21', 2],
    dallah: ['A coffee pot of 700 ml with a long spout, in brass or brushed steel.', 240, 0.5, 'Serving', '7418.10', 4],
    finjan: ['Six small porcelain cups without a handle, plain white or with a gold rim.', 280, 0.45, 'Serving', '6911.10', 3]
  };
  // A price that is struck through on the site: SKU, the price before.
  D.COMPARE = { 'KC-SEC-3': 60, 'KC-VAS-L': 56, 'MD-SET-1': 16800, 'DB-ESP-1K': 216 };
  D.meta = function (p) {
    var m = D.PMETA[p.id] || ['', 0, 0.4, '', '', 0];
    return { desc: p.desc !== undefined ? p.desc : m[0], made: p.made !== undefined ? p.made : m[1], ratio: m[2], type: p.type !== undefined ? p.type : m[3], hs: p.hs !== undefined ? p.hs : m[4], photos: p.photos !== undefined ? p.photos : m[5] };
  };
  D.vCost = function (p, v) { return v.cost !== undefined && v.cost !== '' ? Number(v.cost) : rc(v.price * D.meta(p).ratio, D.store(p.store).cur); };
  D.vCompare = function (v) { return v.compare !== undefined ? Number(v.compare) || 0 : (D.COMPARE[v.sku] || 0); };
  D.barcode = function (sku) { var h = 11; for (var i = 0; i < sku.length; i++) { h = (h * 33 + sku.charCodeAt(i)) % 999999937; } return '0' + ('00000000000' + (h * 97 % 99999999999)).slice(-11); };
  // The address of a product keeps the script it was written in.
  D.slug = function (name) { var s = String(name || '').trim().toLowerCase(); try { s = s.replace(new RegExp('[^\\p{L}\\p{N}]+', 'gu'), '-'); } catch (e) { s = s.replace(/[^a-z0-9]+/g, '-'); } return s.replace(/^-+|-+$/g, ''); };
  D.types = function (store) { var out = []; D.products.forEach(function (p) { var t = D.meta(p).type; if (p.store === store && t && out.indexOf(t) < 0) { out.push(t); } }); return out; };
  D.variant = function (sku, S) { var hit = null; D.prodsNow(S).forEach(function (p) { p.variants.forEach(function (v) { if (v.sku === sku) { hit = { p: p, v: v }; } }); }); return hit; };
  D.priceText = function (p) { var cur = D.store(p.store).cur; var ps = p.variants.map(function (v) { return Number(v.price) || 0; }); var lo = Math.min.apply(null, ps), hi = Math.max.apply(null, ps); return lo === hi ? D.fm(lo, cur) : D.fm(lo, cur) + ' to ' + D.fm(hi, cur); };
  D.minPrice = function (p) { return Math.min.apply(null, p.variants.map(function (v) { return Number(v.price) || 0; })); };

  // Stars come from the plugin Product reviews: average, how many.
  D.RATING = { mug: [4.8, 212], plates: [4.7, 61], dripper: [4.9, 88], bowl: [4.6, 54], vase: [4.4, 37], cups: [4.8, 70], platter: [4.5, 12], teapot: [4.9, 33], seconds: [4.2, 41], matcha: [4.9, 340], chasen: [4.6, 58], chawan: [4.8, 21], sencha: [4.7, 160], hojicha: [4.6, 77], starter: [4.9, 45], chashaku: [4.5, 19], natsume: [4.3, 8], guji: [4.8, 201], haraz: [4.9, 64], blend: [4.7, 288], qahwa: [4.8, 140], dallah: [4.6, 25], finjan: [4.5, 39] };
  // who, stars, what they wrote, days ago, variant
  D.REVIEWS = {
    mug: [['maya', 5, 'The Moss glaze is deeper than in the photo. Bought two more for my sister.', 3, 'Moss / 350 ml'], ['noah', 4, 'A lovely mug. The 350 ml is heavier than I thought it would be.', 11, 'Ink / 350 ml'], ['zoe', 5, 'Our cafe uses six of these every day. Not one chip so far.', 26, 'Oat / 250 ml']],
    dripper: [['amelia', 5, 'Slower than my plastic one and the cup is cleaner. Worth it.', 5, 'Oat'], ['sofia', 4, 'Beautiful. I am still waiting for the Moss one to come back.', 9, 'Ink']],
    plates: [['hannah', 5, 'They stack flat, which my old plates never did.', 8, 'Oat'], ['ingrid', 4, 'One plate is a little darker than the other three. I like it.', 30, 'Moss']],
    teapot: [['mateo', 5, 'It really does not drip.', 2, 'Ink']],
    matcha: [['haruka', 5, 'とても鮮やかな緑で、苦味がほとんどありません。', 4, '30 g'], ['mina', 5, 'The best matcha I could get shipped to Seoul. The 100 g tin lasts me a month.', 12, '100 g'], ['emma', 4, 'Very good. The tin arrived with a small dent.', 20, '30 g']],
    starter: [['emma', 5, 'I had never made matcha. The card in the box was enough to start.', 15, 'One set']],
    guji: [['layla', 5, 'قهوة رائعة، نكهة الياسمين واضحة جدا.', 2, '250 g / Whole bean'], ['noura', 5, 'Roasted on Thursday, at my door on Friday.', 6, '250 g / Filter'], ['yusuf', 4, 'Great as a filter coffee, a bit light for espresso.', 18, '1 kg / Whole bean']],
    blend: [['yusuf', 5, 'I order four bags every month for the office.', 7, '250 g'], ['omar', 4, 'Strong and smooth. I wish there was a 500 g bag.', 21, '1 kg']]
  };

  // Collections of each store: id, name, kind, products (manual) or rules (automatic), more
  D.COLS = {
    kiln: [
      ['table', 'Tableware', 'manual', ['plates', 'bowl', 'platter', 'mug'], { local: 'Vajilla', menu: true, home: true, made: 680, note: 'Everything for the table.' }],
      ['coffee', 'Coffee and tea', 'manual', ['mug', 'dripper', 'cups', 'teapot'], { local: 'Café y té', menu: true, made: 400, note: 'For the first cup of the day.' }],
      ['under40', 'Under $40', 'rule', [['price', 'lt', 40], ['stock', 'gt', 0]], { local: 'Menos de $40', menu: true, made: 220, note: 'Small things that make a good gift.' }],
      ['moss', 'Moss glaze', 'rule', [['option', 'has', 'Moss']], { local: 'Esmalte musgo', made: 180, note: 'Every piece in our green glaze.' }],
      ['rated', 'Best rated', 'rule', [['rating', 'gte', 4.8]], { local: 'Mejor valorados', home: true, made: 60, plug: 'Product reviews', note: 'What buyers gave the most stars.' }],
      ['gifts', 'Gifts', 'manual', ['vase', 'cups', 'seconds'], { local: '', made: 30, note: 'Picked by hand for the season.' }],
      ['studio', 'Studio samples', 'manual', ['incense'], { local: '', hidden: true, made: 6, note: 'Not on the site yet.' }]
    ],
    matcha: [
      ['tea', 'Tea', 'manual', ['matcha', 'sencha', 'hojicha'], { local: 'お茶', menu: true, home: true, made: 590, note: 'Loose tea and matcha.' }],
      ['ware', 'Teaware', 'manual', ['chasen', 'chawan', 'chashaku', 'natsume'], { local: '茶道具', menu: true, made: 570, note: 'The tools of a bowl of tea.' }],
      ['sets', 'Sets and gifts', 'manual', ['starter'], { local: 'セットとギフト', menu: true, made: 200, note: 'Ready to give.' }],
      ['under5k', 'Under ¥5,000', 'rule', [['price', 'lt', 5000]], { local: '5,000円以下', made: 90, note: 'A small first order.' }]
    ],
    dar: [
      ['beans', 'Beans', 'manual', ['blend', 'guji', 'qahwa', 'haraz'], { local: 'حبوب البن', menu: true, home: true, made: 690, note: 'Roasted every Thursday.' }],
      ['serve', 'Brewing and serving', 'manual', ['dallah', 'finjan'], { local: 'أدوات التقديم', menu: true, made: 270, note: 'For the table and the majlis.' }],
      ['light', 'Light roasts', 'rule', [['text', 'has', 'Light roast']], { local: 'تحميص فاتح', made: 150, note: 'Bright and floral.' }],
      ['under100', 'Under AED 100', 'rule', [['price', 'lt', 100], ['stock', 'gt', 0]], { local: '', made: 40, note: 'A bag to try.' }]
    ]
  };
  D.RULE_FIELDS = [['price', 'Price', [['lt', 'is under'], ['gt', 'is over']]], ['option', 'A variant', [['has', 'has the option']]], ['text', 'Name or tagline', [['has', 'contains']]], ['type', 'Type', [['is', 'is']]], ['stock', 'Units to sell', [['gt', 'are more than']]], ['rating', 'Rating', [['gte', 'is at least']]]];
  D.ruleText = function (r, cur) {
    if (r[0] === 'price') { return 'Price is ' + (r[1] === 'lt' ? 'under ' : 'over ') + D.fm(Number(r[2]) || 0, cur); }
    if (r[0] === 'option') { return 'A variant has the option "' + r[2] + '"'; }
    if (r[0] === 'text') { return 'Name or tagline contains "' + r[2] + '"'; }
    if (r[0] === 'type') { return 'Type is ' + r[2]; }
    if (r[0] === 'stock') { return Number(r[2]) > 0 ? 'More than ' + r[2] + ' to sell' : 'Not sold out'; }
    if (r[0] === 'rating') { return 'Rating is ' + r[2] + ' stars or more'; }
    return String(r[0]);
  };
  D.ruleHit = function (p, r, sim) {
    var val = String(r[2]).toLowerCase(); var num = Number(r[2]) || 0;
    if (r[0] === 'price') { return r[1] === 'lt' ? D.minPrice(p) < num : D.minPrice(p) > num; }
    if (r[0] === 'option') { return p.variants.some(function (v) { return v.label.toLowerCase().indexOf(val) >= 0; }); }
    if (r[0] === 'text') { return (p.name + ' ' + (p.tag || '')).toLowerCase().indexOf(val) >= 0; }
    if (r[0] === 'type') { return D.meta(p).type.toLowerCase() === val; }
    if (r[0] === 'stock') { return p.variants.reduce(function (a, v) { return a + sim.stockOf(v.sku).avail; }, 0) > num; }
    if (r[0] === 'rating') { return D.plugOn((sim && sim.S) || D._S, p.store, 'reviews') && !!D.RATING[p.id] && D.RATING[p.id][0] >= num; } // no stars to read while Product reviews is off in the store
    return false;
  };
  D.SORTS = [['best', 'Best selling first'], ['new', 'Newest first'], ['low', 'Price, low to high'], ['high', 'Price, high to low'], ['name', 'Name, A to Z']];
  D.sortProds = function (list, how) {
    var by = { best: function (a, b) { return b.sold - a.sold; }, 'new': function (a, b) { return D.meta(a).made - D.meta(b).made; }, low: function (a, b) { return D.minPrice(a) - D.minPrice(b); }, high: function (a, b) { return D.minPrice(b) - D.minPrice(a); }, name: function (a, b) { return a.name < b.name ? -1 : 1; } };
    return list.slice().sort(by[how] || by.best);
  };
  // The collections as they are now, for the stores in view. An automatic one is filled here, from the products as they are now.
  D.colsNow = function (sim, S) {
    S = S || {}; var ov = S.col || {}; var all = D.prodsNow(S); var out = [];
    var base = []; D.STORES.forEach(function (s) { D.COLS[s.id].forEach(function (c) { base.push(Object.assign({ id: c[0], store: s.id, name: c[1], kind: c[2], items: c[2] === 'manual' ? c[3] : [], rules: c[2] === 'rule' ? c[3] : [], match: 'all', sort: c[2] === 'rule' ? 'best' : 'hand', local: '', menu: false, home: false, hidden: false, made: 0, note: '', plug: '' }, c[4])); }); });
    base.concat(S.newCols || []).forEach(function (c0) {
      var c = ov[c0.id] ? Object.assign({}, c0, ov[c0.id]) : c0; if (c.deleted || sim.ids.indexOf(c.store) < 0) { return; }
      var mine = all.filter(function (p) { return p.store === c.store; }); var prods;
      if (c.kind === 'rule') {
        prods = mine.filter(function (p) { if (p.status !== 'live' || !c.rules.length) { return false; } var hits = c.rules.map(function (r) { return D.ruleHit(p, r, sim); }); return c.match === 'any' ? hits.some(Boolean) : hits.every(Boolean); });
        prods = D.sortProds(prods, c.sort === 'hand' ? 'best' : c.sort);
      } else {
        prods = c.items.map(function (id) { return mine.filter(function (p) { return p.id === id; })[0]; }).filter(Boolean);
        if (c.sort && c.sort !== 'hand') { prods = D.sortProds(prods, c.sort); }
      }
      out.push(Object.assign({}, c, { prods: prods, n: prods.length, onSite: prods.filter(function (p) { return p.status === 'live'; }).length }));
    });
    return out;
  };
  D.colsOf = function (pid, cols) { return cols.filter(function (c) { return c.prods.some(function (p) { return p.id === pid; }); }); };

  // Stock that is on its way: id, what it is, day it arrives, days from today, [SKU, units]
  D.BATCHES = {
    kiln: [['b1', 'Kiln firing 48', 'Dec 4', 2, [['KC-DRP-MOS', 24], ['KC-MUG-MOS-350', 18], ['KC-TPT-INK', 10]], 'From the studio in Portland'], ['b2', 'Seconds, sorted', 'Dec 9', 7, [['KC-SEC-3', 12], ['KC-VAS-L', 8]], 'From the studio in Portland']],
    matcha: [['b3', 'Lacquer workshop, lot 7', 'Dec 6', 4, [['MD-NTM-BLK', 6], ['MD-CWN-TEN', 4]], 'From Wajima, by courier']],
    dar: [['b4', 'Roast of Thursday', 'Dec 3', 1, [['DB-HRZ-250-FL', 24], ['DB-GUJ-1K-WB', 12], ['DB-HRZ-250-WB', 24]], 'From the roastery in Al Quoz'], ['b5', 'Porcelain, container 2', 'Dec 12', 10, [['DB-FNJ-GLD-6', 20], ['DB-DLH-BRS', 6]], 'From the supplier, by sea']]
  };
  D.batchesNow = function (sim, S) {
    var got = (S && S.recv) || {}; var out = [];
    sim.ids.forEach(function (sid) { D.BATCHES[sid].concat(((S && S.batches) || {})[sid] || []).forEach(function (b) { if (got[b[0]]) { return; }
      var lines = b[4].map(function (l) { var x = D.variant(l[0], S); return x ? { sku: l[0], qty: l[1], name: x.p.name, label: x.v.label, sw: x.v.sw, icon: x.p.icon, prod: x.p.id } : null; }).filter(Boolean);
      out.push({ id: b[0], store: sid, name: b[1], day: b[2], days: b[3], from: b[5], lines: lines, units: lines.reduce(function (a, l) { return a + l.qty; }, 0) }); }); });
    return out.sort(function (a, b) { return a.days - b.days; });
  };
  D.incoming = function (sim, S) { var m = {}; D.batchesNow({ ids: D.STORES.map(function (s) { return s.id; }) }, S).forEach(function (b) { b.lines.forEach(function (l) { m[l.sku] = (m[l.sku] || 0) + l.qty; }); }); return m; };
  // Changes of stock that were not an order: SKU, units, why, minutes ago, who, note
  D.MOVES = [
    ['KC-MUG-OAT-250', 36, 'Received', 2700, 'ana@kilnandco.example', 'Kiln firing 47'], ['KC-BWL-OAT', 20, 'Received', 2700, 'ana@kilnandco.example', 'Kiln firing 47'], ['KC-MUG-MOS-350', -2, 'Damaged', 1620, 'ana@kilnandco.example', 'Chipped on the shelf'],
    ['KC-VAS-L', -1, 'Gift or sample', 3200, 'master@example.com', 'For the photo shoot'], ['KC-PLT-MOS-4', 1, 'Counted', 4400, 'ana@kilnandco.example', 'One more set on the shelf than on the page'], ['KC-SEC-3', -4, 'Counted', 6100, 'ana@kilnandco.example', 'Sold at the Saturday market'],
    ['MD-MAT-30', 40, 'Received', 1500, 'master@example.com', 'Uji, lot 11'], ['MD-CWN-TEN', -1, 'Damaged', 5200, 'master@example.com', 'Cracked in the kiln box'], ['MD-CHS', 12, 'Received', 8800, 'master@example.com', ''],
    ['DB-ESP-250', 60, 'Received', 5800, 'master@example.com', 'Roast of last Thursday'], ['DB-GUJ-250-WB', 40, 'Received', 5800, 'master@example.com', 'Roast of last Thursday'], ['DB-FNJ-GLD-6', -1, 'Damaged', 2300, 'master@example.com', 'One cup broken in the set'], ['DB-DLH-BRS', -1, 'Gift or sample', 7300, 'master@example.com', 'For the cafe window']
  ];
  D.MOVE_TONE = { Received: 'ok', Counted: 'info', Damaged: 'bad', 'Gift or sample': 'mute', Correction: 'info', Order: 'mute', Refund: 'ok', Moved: 'info' };
  // The movement log of the stores in view, newest first: what was changed by hand here, the sample history and one line for each fresh order.
  D.movesNow = function (sim, S, T) {
    var out = [];
    ((S && S.moves) || []).forEach(function (m) { out.push({ sku: m.sku, d: m.d, why: m.why, note: m.note, ago: (T - m.born) / 60, who: m.who }); });
    D.MOVES.forEach(function (m) { out.push({ sku: m[0], d: m[1], why: m[2], note: m[5], ago: m[3] + T / 60, who: m[4] }); });
    sim.orders.forEach(function (o) { if (o.ago > 1440 || o.pay === 'failed') { return; } o.lines.forEach(function (l) { out.push({ sku: l.sku, d: -l.qty, why: 'Order', note: o.no, ago: o.ago, who: o.byHand ? 'the admin' : 'the checkout', hand: !!o.byHand, order: o.id }); }); });
    return out.map(function (m) { var x = D.variant(m.sku, S); if (!x || sim.ids.indexOf(x.p.store) < 0) { return null; } m.name = x.p.name; m.label = x.v.label; m.prod = x.p.id; m.sw = x.v.sw; m.icon = x.p.icon; m.store = x.p.store; return m; }).filter(Boolean).sort(function (a, b) { return a.ago - b.ago; });
  };
  // Units a product sold in the last 30 days: its share of what the store sold, so the sum agrees with the orders of the store.
  var hsh = function (s) { var h = 5; for (var i = 0; i < s.length; i++) { h = (h * 31 + s.charCodeAt(i)) % 9973; } return h; };
  D.units30 = function (p, sim) {
    var v = sim.per[p.store]; var sum = D.products.filter(function (x) { return x.store === p.store; }).reduce(function (a, x) { return a + x.sold; }, 0);
    return sum ? Math.round((p.sold || 0) / sum * v.orders30 * 1.6) : 0;
  };
  // The sales of a product are shared by the variants it was sold with. A variant added later in the editor has sold nothing yet.
  D.vUnits30 = function (p, vr, sim) {
    var base = D.products.filter(function (x) { return x.id === p.id; })[0]; var vs = base ? base.variants : p.variants;
    var i = -1; vs.forEach(function (x, j) { if (x.sku === vr.sku) { i = j; } }); if (i < 0) { vs.forEach(function (x, j) { if (i < 0 && x.label === vr.label) { i = j; } }); } if (i < 0) { return 0; }
    var ws = vs.map(function (x) { return 2 + hsh(x.sku) % 5; }); var tot = ws.reduce(function (a, b) { return a + b; }, 0);
    return Math.round(D.units30(p, sim) * ws[i] / tot);
  };
  D.rev30 = function (p, sim) { return p.variants.reduce(function (a, v) { return a + D.vUnits30(p, v, sim) * (Number(v.price) || 0); }, 0); };
  // With the Stock rule "Take a sold out product off the site" on, a live product with nothing left to sell is hidden from the site. Its saved status stays Live.
  D.offSite = function (p, sim, S) { return !!D.cfg(S, p.store, 'hideOut', false) && p.status === 'live' && !p.oversell && p.variants.length > 0 && p.variants.every(function (v) { return sim.stockOf(v.sku).avail === 0; }); };
  // A variant counts as low or sold out for the shop only when its product is live.
  D.forSale = function (p) { return p.status === 'live'; };
  // The tabs of a stock list: sold out and low count live products only (Stock, the phone and the Overview agree).
  D.stockIn = function (r, tab) { if (tab === 'all') { return true; } if (tab === 'out' || tab === 'low') { return r.state === tab && D.forSale(r.p); } return false; };
  // One variant as the stock boards need it.
  D.stockRow = function (p, v, sim, inc) {
    var k = sim.stockOf(v.sku); var u = D.vUnits30(p, v, sim); var cost = D.vCost(p, v); var cur = D.store(p.store).cur;
    var cover = u > 0 ? Math.floor(k.avail / (u / 30)) : -1;
    return { p: p, v: v, sku: v.sku, prod: p.id, store: p.store, cur: cur, avail: k.avail, comm: k.comm, onHand: k.onHand, lowAt: k.lowAt, state: k.state, incoming: inc[v.sku] || 0, units30: u, cover: cover, cost: cost, value: rc(k.onHand * cost, cur), track: p.track !== false, oversell: !!p.oversell };
  };
  D.stockRows = function (sim, S) { var inc = D.incoming(sim, S); var out = []; sim.prods.forEach(function (p) { if (p.status === 'archived') { return; } p.variants.forEach(function (v) { out.push(D.stockRow(p, v, sim, inc)); }); }); return out; };
  // One product as a row of a list. Every list of products uses this.
  D.prodRow = function (p, sim, S, H, cols) {
    var s = D.store(p.store); var cur = s.cur; var m = D.meta(p); var v0 = p.variants[0] || { sw: '#e6dcc8' };
    var ks = p.variants.map(function (v) { return sim.stockOf(v.sku); });
    var left = ks.reduce(function (a, k) { return a + k.avail; }, 0); var nOut = ks.filter(function (k) { return k.state === 'out'; }).length; var nLow = ks.filter(function (k) { return k.state === 'low'; }).length;
    var off = D.offSite(p, sim, S); var st = p.status === 'draft' || p.status === 'archived' || off ? 'mute' : (nOut === ks.length ? 'bad' : (nOut || nLow ? 'warn' : 'ok'));
    var mine = D.colsOf(p.id, cols || []); var rt = D.plugOn(S, p.store, 'reviews') ? D.RATING[p.id] : null; var u = D.units30(p, sim);
    return { id: p.id, p: p, name: p.name, local: p.local || '', hasLocal: !!p.local, tag: p.tag || '', bg: v0.sw, fg: D.inkOn(v0.sw), icon: H.P[p.icon] || H.P.box, status: D.STAT[p.status] || D.STAT.draft, statusKey: p.status, type: m.type, made: m.made,
      nVar: p.variants.length, varText: D.many(p.variants.length, 'variant'), price: D.priceText(p), left: left, nOut: nOut, nLow: nLow,
      offSite: off, stockText: D.n(left) + ' to sell', stockNote: p.status === 'draft' ? 'not on the site' : off ? 'off the site: sold out' : (nOut === ks.length ? 'sold out' : (nOut ? nOut + ' of ' + ks.length + ' sold out' : (nLow ? nLow + ' low' : 'all in stock'))), stockFg: { ok: '#177a53', warn: '#8a5a00', bad: '#a23a52', mute: '#6f6d68' }[st],
      segs: ks.map(function (k, i) { return { bg: k.state === 'out' ? '#e8b3bf' : (k.state === 'low' ? A : G), tip: p.variants[i].label + ': ' + k.avail }; }),
      cols: mine.slice(0, mine.length > 2 ? 1 : 2).map(function (c) { return { name: c.name }; }), moreCols: mine.length > 2 ? '+' + (mine.length - 1) : '', hasMoreCols: mine.length > 2, noCols: !mine.length, colIds: mine.map(function (c) { return c.id; }),
      hasRating: !!rt, rating: rt ? rt[0].toFixed(1) : '', ratingN: rt ? String(rt[1]) : '', units30: u, units30Text: D.n(u), rev30: D.fm(D.rev30(p, sim), cur), store: s.name, cur: cur,
      go: H.go({ product: p.id }), text: (p.name + ' ' + (p.local || '') + ' ' + (p.tag || '') + ' ' + m.type + ' ' + p.variants.map(function (v) { return v.sku + ' ' + v.label; }).join(' ')).toLowerCase() };
  };
  // What happened to a product, newest first.
  D.prodLog = function (p, S, T) {
    var m = D.meta(p); var out = [];
    ((S && S.plog) || []).filter(function (e) { return e.id === p.id; }).forEach(function (e) { out.push({ t: e.t, n: e.n, min: (T - e.born) / 60, dot: I }); });
    D.MOVES.forEach(function (x) { if (x[2] === 'Received' && p.variants.some(function (v) { return v.sku === x[0]; })) { out.push({ t: x[1] + ' units received', n: (x[5] ? x[5] + ' · ' : '') + D.variant(x[0], S).v.label, min: x[3] + T / 60, dot: G }); } });
    if (D.COMPARE[p.variants[0].sku] || p.variants.some(function (v) { return D.COMPARE[v.sku]; })) { out.push({ t: 'Price lowered', n: 'The price before is struck through on the site', min: 20160 + T / 60, dot: A }); }
    if (m.photos > 0 && m.made > 1) { out.push({ t: D.many(m.photos, 'photo') + ' added', n: 'The first one is the main photo', min: m.made * 1440 - 90 + T / 60, dot: I }); }
    if (m.made > 0 || D.PMETA[p.id]) { out.push({ t: p.status === 'draft' && m.made < 30 ? 'Draft created' : 'Product created', n: 'By ' + (p.store === 'kiln' ? 'ana@kilnandco.example' : 'master@example.com'), min: m.made * 1440 + T / 60, dot: '#a8a5a0' }); }
    return out.sort(function (a, b) { return a.min - b.min; });
  };
  D.plog = function (H, id, t, n) { return { plog: [{ id: id, t: t, n: n, born: H.T }].concat(H.S.plog || []).slice(0, 40) }; };
  // Patches for the shared store: what the editor and the lists change about products and collections.
  D.prodPatch = function (S, ids, patch) { var cur = (S && S.prod) || {}; var o = {}; ids.forEach(function (id) { o[id] = Object.assign({}, cur[id] || {}, patch); }); return { prod: o }; };
  D.colPatch = function (S, id, patch) { var cur = (S && S.col) || {}; var o = {}; o[id] = Object.assign({}, cur[id] || {}, patch); return { col: o }; };
  // What "Import products" brings in: two drafts for each store, so the lists really grow.
  D.IMPORT = {
    kiln: [prod('kiln', 'butter', 'Butter dish', 'box', 'With a lid, for a 250 g block', 'draft', 0, ['Glaze'], [['Oat', 'KC-BTR-OAT', 38, 12, 620, OAT], ['Ink', 'KC-BTR-INK', 38, 8, 620, INK]]), prod('kiln', 'salt', 'Salt cellar', 'bowl', 'A pinch bowl with a cork lid', 'draft', 0, [], [['One size', 'KC-SLT', 16, 30, 140, CLAY]])],
    matcha: [prod('matcha', 'genmaicha', 'Genmaicha', 'leaf', 'Green tea with roasted rice', 'draft', 0, [], [['100 g', 'MD-GEN-100', 1200, 40, 110, '#b9a36a']], '玄米茶'), prod('matcha', 'kyusu', 'Side-handle teapot', 'pot', 'Tokoname clay, 300 ml', 'draft', 0, [], [['300 ml', 'MD-KYU-300', 7800, 6, 320, '#8a4b3a']], '急須')],
    dar: [prod('dar', 'decaf', 'Colombia decaf', 'cup', 'Medium roast, sugar cane process', 'draft', 0, ['Size'], [['250 g', 'DB-DCF-250', 58, 30, 270, '#5a3d30']], 'كولومبيا منزوعة الكافيين'), prod('dar', 'mihmas', 'Mihmas roasting pan', 'pot', 'Hand forged, with a stirring rod', 'draft', 0, [], [['One size', 'DB-MHM', 320, 5, 1400, '#4a4a4a']], 'محماس')]
  };
  D.PMETA.butter = ['Imported from the file. Add a text before it goes live.', 0, 0.36, 'Tableware', '6912.00', 0]; D.PMETA.salt = ['Imported from the file. Add a text before it goes live.', 0, 0.3, 'Tableware', '6912.00', 0];
  D.PMETA.genmaicha = ['Imported from the file. Add a text before it goes live.', 0, 0.4, 'Tea', '0902.10', 0]; D.PMETA.kyusu = ['Imported from the file. Add a text before it goes live.', 0, 0.5, 'Teaware', '6912.00', 0];
  D.PMETA.decaf = ['Imported from the file. Add a text before it goes live.', 0, 0.45, 'Coffee', '0901.22', 0]; D.PMETA.mihmas = ['Imported from the file. Add a text before it goes live.', 0, 0.5, 'Serving', '7323.99', 0];
  // The plan of a store on Mishka Cloud can cap its products. On your own server there is no cap.
  D.cap = function (sim, sid) { var s = D.store(sid); var plan = D.PLANS[s.plan]; var used = sim.per[sid].productsAll; var on = sim.cloud && plan.products > 0; return { on: on, used: used, max: plan.products, full: on && used >= plan.products, plan: plan.name, store: s.name, left: Math.max(0, plan.products - used) }; };
  D.capAsk = function (cap) { return { title: 'The ' + cap.plan + ' plan holds ' + cap.max + ' products', text: cap.store.replace(/\.$/, '') + ' has ' + cap.used + (cap.full ? ', so the plan is full. Archive or delete one, or move the store to the Hosted store plan, which has no cap.' : ', so ' + D.many(cap.left, 'place is', 'places are') + ' left. Drafts and archived products count too. The Hosted store plan has no cap.') + ' On your own server there is no cap at all. The plan is changed on Plan and usage.', ok: 'I see' }; };
  // The form that changes the stock of one variant by hand. The product board and the stock board open the same one.
  D.MAXQ = 99999; // the most units one variant can hold, so a typo of extra zeros is caught
  D.REASONS = ['Counted', 'Received', 'Damaged', 'Gift or sample', 'Correction'];
  D.adjustForm = function (H) {
    var S = H.S; var open = H.st && H.st.form && H.st.form.id === 'adjust'; var init = (open && H.st.form.init) || {}; var fv = (open && H.st.fv) || {};
    var x = D.variant(init.sku || '', S); if (!x) { return { title: 'Change the stock', fields: [], done: function () {} }; }
    var k = H.sim.stockOf(x.v.sku); var mode = fv.mode || 'add'; var qty = Math.floor(Number(fv.qty) || 0);
    var after = mode === 'add' ? k.avail + qty : (mode === 'take' ? k.avail - qty : qty);
    return { title: 'Change the stock', sub: x.p.name + ', ' + x.v.label + ' · ' + x.v.sku + ' · ' + k.avail + ' to sell now' + (k.comm ? ', ' + k.comm + ' more held by open orders' : ''), icon: 'box', w: 620, submit: 'Save the stock',
      fields: [{ k: 'mode', label: 'What happened', kind: 'seg', val: 'add', cols: 3, opts: [['add', 'Add', 'Units came in'], ['take', 'Take away', 'Units are gone'], ['set', 'Set to', 'You counted the shelf']] },
        { k: 'qty', label: mode === 'set' ? 'Units on the shelf to sell' : 'Units', kind: 'num', req: true, min: 0, max: D.MAXQ, val: '', unit: 'units', check: function (v, vals) { var n = Number(v); if (Math.floor(n) !== n) { return 'A whole number is needed.'; } if (vals.mode !== 'set' && n < 1) { return 'At least 1 unit.'; } if (n < 0) { return 'At least 0.'; } if (n > D.MAXQ) { return 'At most ' + D.n(D.MAXQ) + ' units.'; } if (vals.mode === 'add' && k.avail + n > D.MAXQ) { return 'A variant holds ' + D.n(D.MAXQ) + ' at most, so add ' + D.n(Math.max(0, D.MAXQ - k.avail)) + ' or fewer.'; } if (vals.mode === 'take' && n > k.avail) { return 'Only ' + k.avail + ' can be taken away.'; } if (vals.mode === 'set' && n === k.avail) { return 'That is the number it has now.'; } return ''; },
          help: qty || mode === 'set' ? 'After this: ' + Math.max(0, after) + ' to sell.' : '' },
        { k: 'why', label: 'Reason', kind: 'select', val: 'Counted', opts: D.REASONS },
        { k: 'note', label: 'Note for the log', span: 2, ph: 'Optional, such as the batch or who counted', len: 120 }],
      done: function (v) {
        var n = Math.floor(Number(v.qty)); var d = v.mode === 'add' ? n : (v.mode === 'take' ? -n : n - k.avail); if (!d) { return; }
        H.put(D.stockPatch(H, [[x.v.sku, d]], v.why, v.note)); var now = k.avail + d;
        H.toast(x.p.name + ', ' + x.v.label + ': ' + (d > 0 ? '+' : '') + d + ', now ' + now + ' to sell.' + (k.avail === 0 && now > 0 ? ' Buyers can order it again.' : (now === 0 ? ' It shows as sold out.' : '')), { tone: 'ok', undo: function () { H.put(D.stockPatch({ S: H.now(), T: H.T, sim: H.sim }, [[x.v.sku, -d]], 'Correction', 'Undone')); } }); } };
  };
  // Which languages of the store a product has a text in. A product that was added lately is not translated yet.
  // The texts of a product in the second language of its store: name, tagline, description.
  D.TR = {
    mug: ['Taza de gres', 'Torneada a mano, apta para lavavajillas', 'Torneada a mano en Portland con gres moteado. El esmalte se abre en el borde, así que no hay dos iguales. Apta para lavavajillas y microondas.'],
    plates: ['Platos llanos, juego de 4', '26 cm, apilables', ''], dripper: ['Gotero para café', 'Para filtros de papel del tamaño 02', 'Un gotero con tres nervios por dentro, para una extracción lenta y pareja. Encaja en cualquier taza de la tienda.'],
    bowl: ['Cuenco para ramen', '1,1 litros, hondo', ''], vase: ['Florero pequeño', 'Sin esmalte por fuera, esmaltado por dentro', ''], cups: ['Tazas de espresso, par', '80 ml, sin asa', ''], platter: ['Fuente para servir', 'Ovalada, 38 cm', ''], teapot: ['Tetera, 800 ml', 'Con colador de acero', ''],
    matcha: ['', '石臼挽き、一番茶', '宇治の一番茶を石臼で少量ずつ挽きました。鮮やかな緑色で、甘みがあり、苦味はほとんどありません。'], chasen: ['', '百本立', '一本の竹から作った百本立の茶筅です。数秒できめ細かい泡が立ちます。'],
    chawan: ['', '手作り、一点もの', '手作りの茶碗です。釉薬の流れは一つひとつ異なります。'], sencha: ['', '100g袋', '浅蒸しの一番茶です。爽やかで毎日飲みやすい味わいです。'], hojicha: ['', '焙煎、低カフェイン', '香ばしく温かみのある味わいで、カフェインが少なく夜にもおすすめです。'],
    starter: ['', '抹茶、茶筅、茶碗、茶杓', '初めての一服に必要なものを一箱にまとめました。'], chashaku: ['', '竹製', '竹の茶杓です。二杯で一服分の抹茶になります。'], natsume: ['', '黒漆', '今週使う分の抹茶を入れる黒漆の棗です。'],
    guji: ['', 'تحميص فاتح، مغسولة', 'قهوة مغسولة من غوجي بنكهات الياسمين والخوخ والشاي الأسود. نحمصها كل خميس.'], haraz: ['', 'تحميص متوسط، مجففة طبيعيا', 'قهوة من مدرجات حراز بنكهات الفواكه المجففة والكاكاو والتوابل. كميات صغيرة تنفد بسرعة.'],
    blend: ['', 'تحميص داكن', 'الخلطة التي نقدمها في مقهانا: شوكولاتة وبندق ونهاية طويلة.'], qahwa: ['', 'تحميص فاتح، مطحونة', 'قهوة محمصة تحميصا فاتحا ومطحونة مع الهيل الأخضر، جاهزة للدلة.'],
    dallah: ['', '٧٠٠ مل', 'دلة بسعة ٧٠٠ مل وصنبور طويل، من النحاس أو الفولاذ.'], finjan: ['', 'بورسلان', 'ستة فناجين صغيرة من البورسلان، بيضاء أو بحافة ذهبية.']
  };
  // The texts of a product, one entry for each language of its store, in the order of the store.
  D.texts = function (p) {
    var s = D.store(p.store); var tr = D.TR[p.id] || ['', '', ''];
    var lo = { name: p.lname !== undefined ? p.lname : (s.id === 'kiln' ? tr[0] : (p.local || tr[0])), tag: p.ltag !== undefined ? p.ltag : tr[1], desc: p.ldesc !== undefined ? p.ldesc : tr[2] };
    var en = { name: p.name || '', tag: p.tag || '', desc: D.meta(p).desc };
    return s.id === 'kiln' ? [en, lo] : [lo, en];
  };
  D.langsOf = function (p) { var s = D.store(p.store); var tx = D.texts(p); return s.langs.map(function (l, i) { var t = tx[i]; var miss = (t.name ? 0 : 1) + (t.desc ? 0 : 1); return { lang: l, ok: !miss, part: miss === 1, miss: miss }; }); };
  D.daySeries = function (p, sim) { var u = D.units30(p, sim); var out = []; for (var i = 0; i < 29; i++) { var w = 0.45 + ((hsh(p.id + i) * 7919 + i * 613) % 100) / 90; out.push(u / 30 * w); } var today = sim.per[p.store].rows.filter(function (o) { return o.ago < 860 && o.pay !== 'failed'; }).reduce(function (a, o) { return a + o.lines.reduce(function (b, l) { return b + (l.prod === p.id ? l.qty : 0); }, 0); }, 0); out.push(today); return out; };
  D.rulesText = function (c, cur) { return c.rules.map(function (r, i) { var t = D.ruleText(r, cur); return i ? t.charAt(0).toLowerCase() + t.slice(1) : t; }).join(c.match === 'any' ? ' or ' : ' and '); };
  D.RULE_OPTS = [['price:lt', 'Price is under'], ['price:gt', 'Price is over'], ['option:has', 'A variant has the option'], ['text:has', 'Name or tagline contains'], ['type:is', 'Type is'], ['stock:gt', 'Not sold out'], ['rating:gte', 'Rating is at least (Product reviews)']];
  D.ruleFrom = function (what, value) { var k = what.split(':'); var v = String(value === undefined ? '' : value).trim(); if (k[0] === 'stock') { return [k[0], k[1], 0]; } if (k[0] === 'price' || k[0] === 'rating') { return [k[0], k[1], Number(v)]; } return [k[0], k[1], v]; };
  D.ruleCheck = function (what, value, cur) { var k = what.split(':')[0]; var v = String(value === undefined ? '' : value).trim(); if (k === 'stock') { return ''; } if (!v) { return 'This is needed.'; } var n = Number(v);
    if (k === 'price') { return isNaN(n) || n <= 0 ? 'A price above 0 is needed.' : (!D.CUR[cur].dec && Math.floor(n) !== n ? cur + ' has no decimals.' : ''); } if (k === 'rating') { return isNaN(n) || n < 1 || n > 5 ? 'Between 1 and 5 stars.' : ''; } return ''; };
  // One collection as a card or a row needs it.
  D.colRow = function (c, sim, H) {
    var s = D.store(c.store); var u = c.prods.reduce(function (a, p) { return a + D.units30(p, sim); }, 0);
    return { id: c.id, c: c, name: c.name, local: c.local || '', hasLocal: !!c.local, kind: c.kind, isRule: c.kind === 'rule', n: c.n, nText: D.many(c.n, 'product'), store: s.name, cur: s.cur,
      kindPill: c.kind === 'rule' ? D.pill('info', 'Automatic') : D.pill('mute', 'Kept by hand'), line: c.kind === 'rule' ? D.rulesText(c, s.cur) : (c.note || 'Picked by hand'),
      tiles: [0, 1, 2, 3].map(function (i) { var p = c.prods[i]; var v = p ? p.variants[i % p.variants.length] : null; return { bg: v ? v.sw : '#f2f1ec', fg: v ? D.inkOn(v.sw) : '#cfcdc6', icon: p ? (H.P[p.icon] || H.P.box) : H.P.plus, op: p ? '1' : '0.5' }; }),
      menu: !!c.menu, home: !!c.home, hidden: !!c.hidden, plug: c.plug || '', hasPlug: !!c.plug, units: u, unitsText: D.n(u) + ' sold in 30 days', go: H.go({ collection: c.id }), text: (c.name + ' ' + (c.local || '') + ' ' + (c.note || '')).toLowerCase() };
  };
