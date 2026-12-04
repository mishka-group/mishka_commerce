// One sample world for every page of the Mishka Commerce design: one install of an agency with three stores.
// Names and numbers must agree across pages, so they live here. makeData() is called once per page;
// D.sim(T, S) gives the live values T seconds after the shared start, for the store (or all stores) that is picked.
// A total is always BASE (what happened before the rows that are drawn) plus the rows, counted here and nowhere else.
function makeData() {
  var G = '#1f9d6b', A = '#e0a23a', R = '#c8546d', N = '#e4e2dc', I = '#6d69e6';
  var D = {};
  var T0 = new Date(2026, 11, 2, 14, 20).getTime();
  var NOW_MIN = 860; // minutes since midnight at the shared start: "today" is what is newer than this
  var MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  var p2 = function (n) { return (n < 10 ? '0' : '') + n; };
  D.date = function (min, time) { var d = new Date(T0 - min * 60000); var s = MON[d.getMonth()] + ' ' + d.getDate() + ', ' + d.getFullYear(); return time ? s + ', ' + p2(d.getHours()) + ':' + p2(d.getMinutes()) : s; };
  D.day = function (min) { var d = new Date(T0 - min * 60000); return MON[d.getMonth()] + ' ' + d.getDate(); };
  D.ago = function (min) { min = Math.max(0, min); return min < 1 ? 'just now' : (min < 60 ? Math.floor(min) + ' min ago' : (min < 1440 ? Math.floor(min / 60) + ' h ago' : Math.floor(min / 1440) + ' d ago')); };
  D.n = function (n) { return String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ','); };
  D.many = function (n, word, plural) { return n + ' ' + (n === 1 ? word : (plural || word + 's')); };
  // Money: every store sells in its own currency. A master on All stores reads sums in USD at a fixed sample rate.
  D.CUR = { USD: { sym: '$', dec: 2, usd: 1 }, JPY: { sym: '¥', dec: 0, usd: 0.0066 }, AED: { sym: 'AED ', dec: 2, usd: 0.2723 } };
  D.fm = function (n, cur) { var c = D.CUR[cur || 'USD']; var s = Math.abs(n).toFixed(c.dec); var parts = s.split('.'); parts[0] = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, ','); return (n < 0 ? '-' : '') + c.sym + parts.join('.'); };
  var rc = function (n, cur) { var m = Math.pow(10, D.CUR[cur].dec); return Math.round(n * m) / m; };
  D.TONE = { ok: ['#edf7f1', '#177a53', G], warn: ['#fdf3dc', '#8a5a00', A], bad: ['#fbeef1', '#a23a52', R], info: ['#f2f1fc', '#4f4bcc', I], mute: ['#f2f1ec', '#5c5a54', '#a8a5a0'] };
  D.pill = function (t, label) { var o = D.TONE[t] || D.TONE.mute; return { bg: o[0], fg: o[1], dot: o[2], label: label, tone: t }; };
  var st = function (map) { var o = {}; Object.keys(map).forEach(function (k) { o[k] = D.pill(map[k][0], map[k][1]); }); return o; };
  D.PAY = st({ paid: ['ok', 'Paid'], pending: ['warn', 'Awaiting payment'], cod: ['info', 'Pay on delivery'], failed: ['bad', 'Payment failed'], refunded: ['mute', 'Refunded'], partial: ['info', 'Partly refunded'], disputed: ['bad', 'Disputed'], canceled: ['mute', 'Canceled'] });
  D.FUL = st({ 'new': ['warn', 'To ship'], hold: ['bad', 'On hold'], packed: ['info', 'Packed'], part: ['info', 'Partly shipped'], shipped: ['info', 'On its way'], delivered: ['ok', 'Delivered'], returned: ['mute', 'Returned'], none: ['mute', 'Nothing to ship'] });
  D.METHOD = { card: 'Card', apple: 'Apple Pay', bank: 'Bank transfer', cod: 'Cash on delivery', konbini: 'Konbini', paypal: 'PayPal', cash: 'Cash', free: 'No charge' };

  // The install belongs to an agency. Each store is one site of the CMS with its own currency, languages and payment keys.
  D.AGENCY = 'Northlight Studio';
  D.STORES = [
    { id: 'kiln', name: 'Kiln & Co.', host: 'kilnandco.example', what: 'ceramics, made in small batches', cur: 'USD', langs: ['English', 'Español'], prefix: 'KC', top: 10482, plan: 'hosted', home: 'US', incl: false, rate: 0, feePct: 2.9, feeFix: 0.3, every: 24, aov: 78, provider: 'Stripe', dir: 'ltr', tile: '#fbf0e3', ink: '#8a5a00', icon: 'cup',
      base: { orders: 10431, customers: 6120, returning: 31, avail: 3180.4 }, wave: [1480, 420, 260] },
    { id: 'matcha', name: '抹茶堂 Matcha-dō', host: 'matchado.example', what: 'tea and teaware', cur: 'JPY', langs: ['日本語', 'English'], prefix: 'MD', top: 3127, plan: 'free', home: 'JP', incl: true, rate: 10, feePct: 3.6, feeFix: 0, every: 55, aov: 7400, provider: 'Stripe', dir: 'ltr', tile: '#e9f6ef', ink: '#177a53', icon: 'leaf',
      base: { orders: 3098, customers: 1904, returning: 38, avail: 212400 }, wave: [96000, 30000, 18000] },
    { id: 'dar', name: 'دار البن Dar Al-Bunn', host: 'daralbunn.example', what: 'a coffee roaster', cur: 'AED', langs: ['العربية', 'English'], prefix: 'DB', top: 5564, plan: 'hosted', home: 'AE', incl: true, rate: 5, feePct: 2.9, feeFix: 1, every: 37, aov: 168, provider: 'Stripe and PayPal', dir: 'rtl', tile: '#eef1fb', ink: '#3d55b8', icon: 'pot',
      base: { orders: 5531, customers: 2760, returning: 44, avail: 9120.75 }, wave: [5200, 1500, 900] }
  ];
  D.store = function (id) { return D.STORES.filter(function (s) { return s.id === id; })[0] || D.STORES[0]; };
  // Mishka Cloud plans. The numbers are the sample values of the business review: confirm them before they ship.
  // The share of the sales of a store that goes through a provider. Mishka Cloud takes its fee only on that part: never on cash on delivery or a bank transfer.
  D.byProv = function (sid) { return 1 - ((D.DASH[sid] || {}).pay || []).filter(function (m) { return m[0] === 'cod' || m[0] === 'bank'; }).reduce(function (a, m) { return a + m[1]; }, 0) / 100; };
  D.PLANS = { free: { id: 'free', name: 'Free', price: 0, products: 10, fee: 1, note: '10 products, 3 people, no digital goods or subscriptions' }, hosted: { id: 'hosted', name: 'Hosted store', price: 79, products: 0, fee: 1, note: 'hosting, updates, backups and support' } };

  // Products. A variant row is: label, SKU, price, in stock, weight in grams, colour of its tile.
  var OAT = '#e6dcc8', MOSS = '#8f9f7c', INK = '#343846', CLAY = '#c98a6b';
  var prod = function (store, id, name, icon, tag, status, sold, opts, vars, local) {
    return { id: id, store: store, name: name, local: local || '', icon: icon, tag: tag, status: status, sold: sold, opts: opts,
      variants: vars.map(function (v, i) { return { id: id + '-' + i, label: v[0], sku: v[1], price: v[2], stock: v[3], weight: v[4], sw: v[5] || OAT }; }) };
  };
  D.products = [
    prod('kiln', 'mug', 'Stoneware mug', 'cup', 'Hand thrown, dishwasher safe', 'live', 1840, ['Glaze', 'Size'], [['Oat / 250 ml', 'KC-MUG-OAT-250', 28, 34, 380, OAT], ['Oat / 350 ml', 'KC-MUG-OAT-350', 32, 21, 460, OAT], ['Moss / 250 ml', 'KC-MUG-MOS-250', 28, 12, 380, MOSS], ['Moss / 350 ml', 'KC-MUG-MOS-350', 32, 3, 460, MOSS], ['Ink / 250 ml', 'KC-MUG-INK-250', 28, 40, 380, INK], ['Ink / 350 ml', 'KC-MUG-INK-350', 32, 18, 460, INK]]),
    prod('kiln', 'plates', 'Dinner plates, set of 4', 'plate', '26 cm, stackable', 'live', 412, ['Glaze'], [['Oat', 'KC-PLT-OAT-4', 96, 14, 3200, OAT], ['Moss', 'KC-PLT-MOS-4', 96, 6, 3200, MOSS]]),
    prod('kiln', 'dripper', 'Pour-over dripper', 'pot', 'Fits size 02 paper filters', 'live', 655, ['Glaze'], [['Oat', 'KC-DRP-OAT', 42, 22, 520, OAT], ['Moss', 'KC-DRP-MOS', 42, 0, 520, MOSS], ['Ink', 'KC-DRP-INK', 42, 9, 520, INK]]),
    prod('kiln', 'bowl', 'Ramen bowl', 'bowl', '1.1 litre, deep', 'live', 508, ['Glaze'], [['Oat', 'KC-BWL-OAT', 36, 27, 740, OAT], ['Ink', 'KC-BWL-INK', 36, 15, 740, INK]]),
    prod('kiln', 'vase', 'Bud vase', 'vase', 'Unglazed outside, glazed inside', 'live', 377, ['Size'], [['Small', 'KC-VAS-S', 24, 31, 210, CLAY], ['Medium', 'KC-VAS-M', 34, 12, 380, CLAY], ['Large', 'KC-VAS-L', 48, 2, 640, CLAY]]),
    prod('kiln', 'cups', 'Espresso cups, pair', 'cup', '80 ml, no handle', 'live', 590, ['Glaze'], [['Oat', 'KC-ESP-OAT-2', 30, 19, 300, OAT], ['Moss', 'KC-ESP-MOS-2', 30, 25, 300, MOSS], ['Ink', 'KC-ESP-INK-2', 30, 8, 300, INK]]),
    prod('kiln', 'platter', 'Serving platter', 'plate', '38 cm oval', 'live', 143, [], [['One size', 'KC-PLA-OAT', 68, 7, 1900, OAT]]),
    prod('kiln', 'teapot', 'Teapot, 800 ml', 'pot', 'With a steel strainer', 'live', 201, ['Glaze'], [['Oat', 'KC-TPT-OAT', 84, 4, 980, OAT], ['Ink', 'KC-TPT-INK', 84, 1, 980, INK]]),
    prod('kiln', 'seconds', 'Seconds box', 'box', 'Three pieces with small flaws', 'live', 320, [], [['One size', 'KC-SEC-3', 40, 0, 1500, CLAY]]),
    prod('kiln', 'incense', 'Incense holder', 'star', 'A new piece, not for sale yet', 'draft', 0, [], [['One size', 'KC-INC', 18, 0, 120, CLAY]]),
    prod('matcha', 'matcha', 'Ceremonial matcha', 'leaf', 'Stone ground, first harvest', 'live', 2210, ['Size'], [['30 g', 'MD-MAT-30', 3200, 46, 60, '#7d9a4f'], ['100 g', 'MD-MAT-100', 8900, 14, 140, '#7d9a4f']], '儀式用抹茶'),
    prod('matcha', 'chasen', 'Bamboo whisk', 'brush', '100 prongs', 'live', 640, [], [['One size', 'MD-CHS', 4800, 9, 40, '#d8c49a']], '茶筅'),
    prod('matcha', 'chawan', 'Tea bowl', 'bowl', 'Made by hand, each one differs', 'live', 188, ['Glaze'], [['Shino white', 'MD-CWN-SHI', 9800, 5, 420, '#ece6da'], ['Tenmoku black', 'MD-CWN-TEN', 12800, 2, 440, '#2e2a28']], '茶碗'),
    prod('matcha', 'sencha', 'Sencha, first flush', 'leaf', '100 g pouch', 'live', 1520, [], [['100 g', 'MD-SEN-100', 1800, 60, 110, '#9db36a']], '煎茶'),
    prod('matcha', 'hojicha', 'Hojicha', 'leaf', 'Roasted, low in caffeine', 'live', 910, [], [['100 g', 'MD-HOJ-100', 1400, 38, 110, '#a9794f']], 'ほうじ茶'),
    prod('matcha', 'starter', 'Matcha starter set', 'box', 'Matcha, whisk, bowl and scoop', 'live', 305, [], [['One set', 'MD-SET-1', 14500, 7, 900, '#7d9a4f']], '抹茶入門セット'),
    prod('matcha', 'chashaku', 'Tea scoop', 'tag', 'Bamboo', 'live', 420, [], [['One size', 'MD-CSK', 1200, 22, 15, '#d8c49a']], '茶杓'),
    prod('matcha', 'natsume', 'Tea caddy', 'box', 'Black lacquer', 'live', 96, [], [['Black lacquer', 'MD-NTM-BLK', 5400, 0, 160, '#2e2a28']], '棗'),
    prod('dar', 'guji', 'Ethiopia Guji', 'cup', 'Light roast, washed', 'live', 1730, ['Size', 'Grind'], [['250 g / Whole bean', 'DB-GUJ-250-WB', 62, 48, 270, '#6b4a3a'], ['250 g / Filter', 'DB-GUJ-250-FL', 62, 20, 270, '#6b4a3a'], ['1 kg / Whole bean', 'DB-GUJ-1K-WB', 215, 6, 1040, '#6b4a3a']], 'إثيوبيا غوجي'),
    prod('dar', 'haraz', 'Yemen Haraz', 'cup', 'Medium roast, natural', 'live', 402, ['Size', 'Grind'], [['250 g / Whole bean', 'DB-HRZ-250-WB', 118, 9, 270, '#7a4f3c'], ['250 g / Filter', 'DB-HRZ-250-FL', 118, 3, 270, '#7a4f3c']], 'يمني حراز'),
    prod('dar', 'blend', 'House espresso blend', 'cup', 'Dark roast', 'live', 2480, ['Size'], [['250 g', 'DB-ESP-250', 54, 70, 270, '#3d2b24'], ['1 kg', 'DB-ESP-1K', 189, 12, 1040, '#3d2b24']], 'خلطة الإسبريسو'),
    prod('dar', 'qahwa', 'Arabic coffee with cardamom', 'leaf', 'Light roast, ground', 'live', 1190, [], [['500 g', 'DB-QHW-500', 48, 33, 520, '#c9a96a']], 'قهوة عربية بالهيل'),
    prod('dar', 'dallah', 'Dallah coffee pot', 'pot', '700 ml', 'live', 214, ['Finish'], [['Brass', 'DB-DLH-BRS', 240, 4, 850, '#c8a14d'], ['Steel', 'DB-DLH-STL', 180, 11, 800, '#b9bcc2']], 'دلة'),
    prod('dar', 'finjan', 'Finjan cups, set of 6', 'cup', 'Porcelain', 'live', 356, ['Finish'], [['White', 'DB-FNJ-WHT-6', 95, 15, 420, '#f1efe9'], ['Gold rim', 'DB-FNJ-GLD-6', 120, 0, 420, '#e2c98a']], 'فناجين، طقم ٦')
  ];
  D.prod = function (id) { return D.products.filter(function (p) { return p.id === id; })[0] || D.products[0]; };
  D.productsOf = function (ids) { return D.products.filter(function (p) { return ids.indexOf(p.store) >= 0; }); };
  // The products as they are now: what the editor saved (S.prod), what was added (S.newProds), minus what was deleted.
  D.prodsNow = function (S) {
    S = S || {}; var ov = S.prod || {};
    return D.products.concat(S.newProds || []).map(function (p) { return ov[p.id] ? Object.assign({}, p, ov[p.id]) : p; }).filter(function (p) { return p.status !== 'deleted'; });
  };
  D.prodNow = function (id, S) { return D.prodsNow(S).filter(function (p) { return p.id === id; })[0] || null; };
  // A variant is low from this number down. A store admin can set it for each variant on the Stock board.
  D.lowAt = function (sku, S, sid) { var r = (S && S.reorder) || {}; return r[sku] === undefined ? (sid && D.cfg ? D.cfg(S, sid, 'lowAt', 5) : 5) : r[sku]; }; /* a variant's own number, else the low line of its store (Settings) */
  // A change of stock made by hand: the patch for the shared store (new numbers and a line of the movement log).
  D.stockPatch = function (H, items, why, note) {
    var S = H.S; var stk = Object.assign({}, S.stk || {}); var moves = (S.moves || []).slice();
    items.forEach(function (it) { if (!it[1]) { return; } stk[it[0]] = (stk[it[0]] || 0) + it[1]; moves.unshift({ sku: it[0], d: it[1], why: why, note: note || '', born: H.T, who: H.sim.master ? 'master@example.com' : 'ana@kilnandco.example' }); });
    return { stk: stk, moves: moves.slice(0, 60) };
  };
  // A dark tile gets light ink and the other way round.
  D.inkOn = function (hex) { var n = parseInt(hex.slice(1), 16); var l = (0.299 * (n >> 16) + 0.587 * ((n >> 8) & 255) + 0.114 * (n & 255)); return l < 140 ? '#ffffff' : '#4a463c'; };

  // id, store, name, email, street, city, region, postcode, country code, country, sales tax %, customer since (days), name in their own script
  D.customers = [
    ['maya', 'kiln', 'Maya Lindqvist', 'maya@lindqvist.example', '418 SE Alder St', 'Portland', 'OR', '97214', 'US', 'United States', 0, 412],
    ['hannah', 'kiln', 'Hannah Cohen', 'hannah.cohen@example.com', '2201 E Pine St, Apt 4', 'Seattle', 'WA', '98122', 'US', 'United States', 10.35, 75],
    ['amelia', 'kiln', 'Amelia Brooks', 'amelia@brooks.example', '77 Wythe Ave', 'Brooklyn', 'NY', '11249', 'US', 'United States', 8.88, 180],
    ['mateo', 'kiln', 'Mateo Silva', 'mateo.silva@example.com', '1604 Holly St', 'Austin', 'TX', '78702', 'US', 'United States', 0, 44],
    ['priya', 'kiln', 'Priya Nair', 'priya.nair@example.com', '3150 N Sheffield Ave', 'Chicago', 'IL', '60657', 'US', 'United States', 0, 96],
    ['lukas', 'kiln', 'Lukas Brandt', 'lukas@brandt-digital.example', 'Oderberger Str. 12', 'Berlin', '', '10435', 'DE', 'Germany', 0, 510],
    ['tomas', 'kiln', 'Tomás Rivera', 'tomas@rivera.example', '940 Felspar St', 'San Diego', 'CA', '92109', 'US', 'United States', 7.75, 150],
    ['zoe', 'kiln', 'Zoe Carter', 'zoe@carter.example', '1288 Clarkson St', 'Denver', 'CO', '80218', 'US', 'United States', 0, 61],
    ['daniel', 'kiln', 'Daniel Okafor', 'daniel.okafor@example.com', '55 Rio Vista Ave', 'Oakland', 'CA', '94611', 'US', 'United States', 10.25, 300],
    ['kenji', 'kiln', 'Kenji Watanabe', 'kenji.w@example.com', '1717 Mott-Smith Dr', 'Honolulu', 'HI', '96822', 'US', 'United States', 0, 220],
    ['ingrid', 'kiln', 'Ingrid Solberg', 'ingrid@solberg.example', 'Markveien 28', 'Oslo', '', '0554', 'NO', 'Norway', 0, 128],
    ['noah', 'kiln', 'Noah Tremblay', 'noah@tremblay.example', '2110 N 13th St', 'Boise', 'ID', '83702', 'US', 'United States', 0, 205],
    ['olivier', 'kiln', 'Olivier Dubois', 'olivier@dubois.example', '4521 Rue Saint-Denis', 'Montréal', 'QC', 'H2J 2L4', 'CA', 'Canada', 0, 330],
    ['sofia', 'kiln', 'Sofia Marchetti', 'sofia@studiomarchetti.example', '88 Ossington Ave', 'Toronto', 'ON', 'M6J 2Z4', 'CA', 'Canada', 0, 260],
    ['haruka', 'matcha', 'Haruka Sato', 'haruka.sato@example.jp', '中京区 三条通 2-14', 'Kyoto', '', '604-8004', 'JP', 'Japan', 10, 290, '佐藤 遥'],
    ['ren', 'matcha', 'Ren Takahashi', 'ren.t@example.jp', '世田谷区 北沢 3-9-1', 'Tokyo', '', '155-0031', 'JP', 'Japan', 10, 140, '高橋 蓮'],
    ['yui', 'matcha', 'Yui Nakamura', 'yui.nakamura@example.jp', '北区 中津 1-5-22', 'Osaka', '', '531-0071', 'JP', 'Japan', 10, 88, '中村 結衣'],
    ['sota', 'matcha', 'Sota Kobayashi', 'sota.k@example.jp', '中央区 大名 2-6-8', 'Fukuoka', '', '810-0041', 'JP', 'Japan', 10, 51, '小林 颯太'],
    ['emma', 'matcha', 'Emma Laurent', 'emma@laurent.example', '14 Rue Oberkampf', 'Paris', '', '75011', 'FR', 'France', 0, 30],
    ['mina', 'matcha', 'Mina Park', 'mina.park@example.kr', '서교동 395-17', 'Seoul', '', '04044', 'KR', 'South Korea', 0, 201, '박민아'],
    ['layla', 'dar', 'Layla Al-Mansoori', 'layla@almansoori.example', 'Villa 12, Street 8B, Jumeirah 1', 'Dubai', '', '', 'AE', 'United Arab Emirates', 5, 365, 'ليلى المنصوري'],
    ['omar', 'dar', 'Omar Haddad', 'omar.haddad@example.ae', 'Al Reem Island, Tower C, 1904', 'Abu Dhabi', '', '', 'AE', 'United Arab Emirates', 5, 120, 'عمر حداد'],
    ['fatima', 'dar', 'Fatima Al-Zahrani', 'fatima.z@example.sa', 'Al Olaya, King Fahd Rd 3320', 'Riyadh', '', '12214', 'SA', 'Saudi Arabia', 0, 64, 'فاطمة الزهراني'],
    ['khalid', 'dar', 'Khalid Rahman', 'khalid@rahman.example', 'Al Majaz 2, Building 41, 603', 'Sharjah', '', '', 'AE', 'United Arab Emirates', 5, 240, 'خالد رحمن'],
    ['noura', 'dar', 'Noura Saleh', 'noura.saleh@example.ae', 'Dubai Marina, Bay Central, 2207', 'Dubai', '', '', 'AE', 'United Arab Emirates', 5, 19, 'نورة صالح'],
    ['yusuf', 'dar', 'Yusuf Darwish', 'yusuf@darwish.example', 'West Bay, Zone 61, Street 831', 'Doha', '', '', 'QA', 'Qatar', 0, 410, 'يوسف درويش']
  ].map(function (c) { return { id: c[0], store: c[1], name: c[2], email: c[3], street: c[4], city: c[5], region: c[6], zip: c[7], cc: c[8], country: c[9], rate: c[10], since: c[11], local: c[12] || '' }; });
  D.cust = function (id) { return D.customers.filter(function (c) { return c.id === id; })[0] || { id: id, store: 'kiln', name: String(id).replace(/^./, function (c) { return c.toUpperCase(); }), email: id + '@example.com', street: '1 Main St', city: 'Portland', region: 'OR', zip: '97201', cc: 'US', country: 'United States', rate: 0, since: 1, local: '' }; };
  D.place = function (c) { return c.city + (c.region ? ', ' + c.region : '') + ' · ' + c.cc; };

  // Shipping rates of each store: id, name, where ('home', a country code or '*'), price, free from this subtotal (0 = never), how long, per extra kg
  D.SHIP = {
    kiln: [['std', 'Standard post', 'home', 6, 80, '3 to 5 days', 0], ['exp', 'Express courier', 'home', 18, 0, '1 to 2 days', 0], ['ca', 'Canada, tracked', 'CA', 14, 0, '6 to 9 days', 0], ['intl', 'International, by weight', '*', 24, 0, '8 to 14 days', 6]],
    matcha: [['std', 'Standard parcel', 'home', 600, 8000, '1 to 2 days', 0], ['intl', 'International, tracked', '*', 2400, 0, '5 to 9 days', 0]],
    dar: [['std', 'Next day in the Emirates', 'home', 15, 150, '1 day', 0], ['gcc', 'Gulf courier', '*', 45, 0, '2 to 4 days', 0]]
  };
  D.rateFor = function (s, c, subtotal, grams, express) {
    var list = D.SHIP[s.id]; var home = c.cc === s.home;
    var r = list.filter(function (x) { return home ? x[0] === (express ? 'exp' : 'std') : x[2] === c.cc; })[0] || (home ? list[0] : list[list.length - 1]);
    var free = r[4] > 0 && subtotal >= r[4];
    var amount = free ? 0 : r[3] + (r[6] ? r[6] * Math.max(0, Math.ceil(grams / 1000) - 1) : 0);
    return { id: r[0], name: r[1], amount: amount, free: free, eta: r[5] };
  };
  D.COUPONS = { WELCOME10: { off: 10, note: '10% off a first order' }, STUDIO15: { off: 15, note: '15% off for studios and cafes' } };

  // An order row: customer, lines [product, variant index, quantity], payment, fulfilment, minutes ago, method, coupon, more
  var ROWS = {
    kiln: [
      ['maya', [['mug', 3, 2], ['cups', 1, 1]], 'paid', 'new', 6, 'card'], ['hannah', [['plates', 0, 1]], 'paid', 'new', 14, 'apple'], ['amelia', [['dripper', 0, 1], ['mug', 0, 2]], 'paid', 'new', 31, 'card', 'WELCOME10'],
      ['mateo', [['teapot', 1, 1]], 'paid', 'new', 52, 'card', '', { exp: true }], ['priya', [['bowl', 0, 2], ['bowl', 1, 2]], 'paid', 'packed', 75, 'card'], ['lukas', [['vase', 1, 1], ['vase', 2, 1]], 'paid', 'new', 96, 'card'],
      ['tomas', [['mug', 4, 4]], 'pending', 'none', 118, 'bank'], ['zoe', [['cups', 2, 2]], 'paid', 'packed', 140, 'card'], ['daniel', [['platter', 0, 1]], 'failed', 'none', 171, 'card'],
      ['kenji', [['mug', 5, 2]], 'paid', 'shipped', 260, 'card', '', { exp: true }], ['ingrid', [['plates', 1, 1]], 'paid', 'shipped', 420, 'card'], ['noah', [['bowl', 0, 1], ['cups', 0, 1]], 'paid', 'shipped', 610, 'apple', '', { gift: 'Happy birthday, Dad. See you in June.' }],
      ['olivier', [['vase', 0, 2]], 'paid', 'shipped', 980, 'card'], ['maya', [['dripper', 0, 1]], 'paid', 'delivered', 1500, 'card'], ['amelia', [['mug', 2, 2], ['mug', 3, 2]], 'partial', 'delivered', 1900, 'card', '', { refunded: 28, why: 'One mug arrived chipped. Refunded that mug, the buyer keeps the rest.' }],
      ['sofia', [['dripper', 1, 1], ['mug', 1, 2]], 'paid', 'hold', 2990, 'card', '', { hold: 'Waits for the Moss dripper. The next batch leaves the kiln on Dec 4.' }], ['hannah', [['teapot', 0, 1]], 'paid', 'delivered', 3400, 'card'],
      ['daniel', [['plates', 0, 1], ['platter', 0, 1]], 'paid', 'part', 4300, 'card', '', { sent: [0] }], ['priya', [['seconds', 0, 1]], 'refunded', 'returned', 5800, 'card', '', { why: 'Sent back unopened. Refunded in full when the parcel arrived.' }],
      ['zoe', [['mug', 0, 6]], 'paid', 'delivered', 7400, 'card', 'STUDIO15'], ['lukas', [['bowl', 1, 4]], 'disputed', 'delivered', 9100, 'card'], ['kenji', [['vase', 2, 1]], 'paid', 'delivered', 11800, 'card'],
      ['tomas', [['cups', 0, 2], ['cups', 2, 2]], 'paid', 'delivered', 14600, 'card'], ['mateo', [['plates', 1, 2]], 'paid', 'delivered', 20300, 'card'], ['noah', [['mug', 4, 2]], 'paid', 'delivered', 30100, 'card'], ['ingrid', [['teapot', 0, 1], ['cups', 1, 1]], 'paid', 'delivered', 41000, 'card']
    ],
    matcha: [
      ['haruka', [['matcha', 0, 2], ['chasen', 0, 1]], 'paid', 'new', 22, 'card'], ['emma', [['starter', 0, 1]], 'paid', 'new', 64, 'card'], ['ren', [['sencha', 0, 3]], 'pending', 'none', 130, 'konbini'],
      ['yui', [['chawan', 1, 1]], 'paid', 'shipped', 400, 'card'], ['sota', [['hojicha', 0, 2], ['sencha', 0, 1]], 'paid', 'shipped', 900, 'card'], ['mina', [['matcha', 1, 1]], 'paid', 'delivered', 2000, 'card'],
      ['haruka', [['chashaku', 0, 1], ['matcha', 0, 1]], 'paid', 'delivered', 4100, 'card'], ['ren', [['chawan', 0, 1]], 'paid', 'delivered', 8000, 'card'], ['yui', [['starter', 0, 1]], 'refunded', 'returned', 12000, 'card', '', { why: 'The bowl arrived cracked. Refunded in full.' }]
    ],
    dar: [
      ['layla', [['guji', 0, 2], ['qahwa', 0, 1]], 'paid', 'new', 9, 'card'], ['omar', [['blend', 1, 1]], 'cod', 'new', 27, 'cod'], ['fatima', [['haraz', 0, 1], ['finjan', 0, 1]], 'paid', 'new', 44, 'card'],
      ['khalid', [['dallah', 0, 1]], 'paid', 'packed', 80, 'apple'], ['noura', [['guji', 1, 1]], 'cod', 'shipped', 190, 'cod'], ['yusuf', [['blend', 0, 4]], 'paid', 'shipped', 350, 'paypal'],
      ['layla', [['dallah', 1, 1], ['finjan', 0, 2]], 'paid', 'delivered', 1300, 'card'], ['omar', [['qahwa', 0, 2]], 'paid', 'delivered', 2600, 'cod'], ['khalid', [['haraz', 1, 1]], 'failed', 'none', 3100, 'card'], ['noura', [['guji', 2, 1]], 'paid', 'delivered', 5200, 'card']
    ]
  };
  // The orders that come in while you watch, one after the other.
  var LIVE = {
    kiln: [['priya', [['mug', 0, 2]], 'card'], ['kenji', [['bowl', 1, 2], ['cups', 0, 1]], 'apple'], ['zoe', [['vase', 0, 1]], 'card'], ['maya', [['plates', 1, 1]], 'card'], ['noah', [['dripper', 2, 1], ['mug', 5, 1]], 'card'], ['hannah', [['cups', 1, 2]], 'apple'], ['mateo', [['platter', 0, 1]], 'card'], ['amelia', [['mug', 2, 1]], 'card']],
    matcha: [['sota', [['matcha', 0, 1]], 'card'], ['haruka', [['sencha', 0, 2], ['hojicha', 0, 1]], 'card'], ['yui', [['chashaku', 0, 1]], 'card'], ['ren', [['matcha', 1, 1]], 'card']],
    dar: [['noura', [['blend', 0, 2]], 'card'], ['layla', [['qahwa', 0, 1]], 'apple'], ['khalid', [['guji', 0, 1], ['finjan', 0, 1]], 'card'], ['omar', [['haraz', 0, 1]], 'cod']]
  };
  var mk = function (s, num, r, ago) {
    var c = D.cust(r[0]); var x = r[7] || {}; var cur = s.cur;
    var lines = r[1].map(function (l, i) { var p = D.prod(l[0]); var v = p.variants[l[1]] || p.variants[0];
      return { i: i, prod: p.id, vid: v.id, name: p.name, local: p.local, label: v.label, sku: v.sku, price: v.price, qty: l[2], total: rc(v.price * l[2], cur), grams: v.weight * l[2], sw: v.sw, icon: p.icon, stock: v.stock, sent: !!(x.sent && x.sent.indexOf(i) >= 0) }; });
    var sum = function (f) { return lines.reduce(function (a, l) { return a + f(l); }, 0); };
    var sub = rc(sum(function (l) { return l.total; }), cur); var qty = sum(function (l) { return l.qty; }); var grams = sum(function (l) { return l.grams; });
    var cp = r[6] ? D.COUPONS[r[6]] : null; var disc = cp ? rc(sub * cp.off / 100, cur) : 0;
    var rate = x.hand ? { id: 'hand', name: 'Handed over', amount: 0, free: true, eta: 'no time' } : D.rateFor(s, c, sub - disc, grams, x.exp);
    var abroad = c.cc !== s.home; var taxRate = s.incl ? (abroad ? 0 : s.rate) : c.rate;
    var goods = sub - disc + rate.amount;
    var tax = s.incl ? rc(goods - goods / (1 + taxRate / 100), cur) : rc((sub - disc) * taxRate / 100, cur);
    var total = s.incl ? rc(goods, cur) : rc(goods + tax, cur);
    var method = r[5] || 'card'; var byHand = method === 'cod' || method === 'bank' || method === 'cash';
    var fee = byHand || r[2] === 'failed' ? 0 : rc(total * s.feePct / 100 + s.feeFix, cur);
    var pfee = r[2] === 'failed' || byHand ? 0 : rc(total * D.PLANS[s.plan].fee / 100, cur);
    return { id: s.id + num, no: s.prefix + '-' + num, store: s.id, cur: cur, cust: c.id, lines: lines, items: qty, grams: grams, sub: sub, disc: disc, coupon: r[6] || '',
      ship: rate.amount, shipId: rate.id, shipName: rate.name, shipFree: rate.free, eta: rate.eta, tax: tax, taxRate: taxRate, incl: s.incl, abroad: abroad, total: total, fee: fee, pfee: pfee, net: rc(total - tax - fee, cur),
      pay0: r[2], ful0: r[3], ago0: ago, method: method, refunded0: r[2] === 'refunded' ? total : (x.refunded || 0), why: x.why || '', gift: x.gift || '', hold: x.hold || '', usd: total * D.CUR[cur].usd };
  };
  D.listed = {}; D.STORES.forEach(function (s) { D.listed[s.id] = ROWS[s.id].map(function (r, i) { return mk(s, s.top - i, r, r[4]); }); });
  // A tracking number that is the same on every page.
  D.tracking = function (o) { var h = 7; for (var i = 0; i < o.id.length; i++) { h = (h * 31 + o.id.charCodeAt(i)) % 1000000007; } var n = ('000000000' + h).slice(-9); return (o.shipId === 'exp' ? 'EX' : (o.shipId === 'std' ? 'SP' : 'IT')) + n + D.store(o.store).home; };

  // Returns a buyer asked for: id, order, why, state, minutes ago
  D.RETURNS = { kiln: [['rt1', 'kiln10466', 'The lid rocks when I pour', 'requested', 300], ['rt2', 'kiln10463', 'One mug arrived cracked', 'approved', 1700]], matcha: [], dar: [['rt3', 'dar5558', 'Ordered the steel one by mistake', 'requested', 95]] };
  // Carts that were left: who, value, minutes ago, how far they got, was the reminder sent
  D.CARTS = {
    kiln: [['zoe@carter.example', 96, 38, 'payment', false], ['a visitor', 64, 75, 'cart', false], ['priya.nair@example.com', 128, 190, 'shipping', true], ['a visitor', 42, 260, 'cart', false], ['kenji.w@example.com', 58, 410, 'payment', true], ['a visitor', 24, 900, 'cart', false]],
    matcha: [['yui.nakamura@example.jp', 14500, 120, 'payment', false], ['a visitor', 3200, 300, 'cart', false]],
    dar: [['noura.saleh@example.ae', 240, 55, 'shipping', false], ['a visitor', 62, 140, 'cart', false], ['yusuf@darwish.example', 189, 700, 'payment', true]]
  };
  // What plugins add to the pages. A plugin answers a mishka_installer event; the page draws the answer in a slot.
  D.PLUGINS = [
    { id: 'labels', name: 'Parcel labels', by: D.AGENCY, what: 'Buys and prints a shipping label for an order', slots: ['commerce:order:side', 'commerce:orders:bulk_actions', 'commerce:overview:cards'] },
    { id: 'gift', name: 'Gift notes', by: 'Mishka', what: 'Lets a buyer add a note for the person who gets the parcel', slots: ['commerce:order:main', 'commerce:orders:columns', 'commerce:product_edit:sections'] },
    { id: 'reviews', name: 'Product reviews', by: 'Mishka', what: 'Buyers rate what they bought; the stars show on the site and in the admin', slots: ['commerce:products:columns', 'commerce:product:main', 'commerce:collections:rules'] }
  ];
  // An order has its label when it left the sample data packed or further, or when one was bought or a tracking number was typed here.
  D.hasLabel = function (o) { return !!o.label || ['packed', 'part', 'shipped', 'delivered', 'returned'].indexOf(o.ful0) >= 0; };
  D.needsLabel = function (o) { return !D.hasLabel(o) && (o.ful === 'new' || o.ful === 'packed') && (o.pay === 'paid' || o.pay === 'cod' || o.pay === 'partial'); };
  // A buyer typed into "New order" who is not a customer yet.
  D.guest = function (email, s) {
    var known = D.customers.filter(function (c) { return c.email === email || c.id === 'g:' + email; })[0]; if (known) { return known; }
    var name = email.split('@')[0].split(/[._-]+/).filter(Boolean).map(function (w) { return w.charAt(0).toUpperCase() + w.slice(1); }).join(' ') || 'New buyer';
    var c = { id: 'g:' + email, store: s.id, name: name, email: email, street: 'No address given yet', city: s.city, region: '', zip: '', cc: s.home, country: String(s.country).replace(/^the /, ''), rate: s.incl ? s.rate : 0, since: 0, local: '' };
    D.customers.push(c); return c;
  };
  D.labelCost = function (o) { var s = D.store(o.store); var base = { USD: 4.2, JPY: 520, AED: 12 }[s.cur]; var per = { USD: 1.3, JPY: 160, AED: 4 }[s.cur]; return rc(base + per * Math.ceil(o.grams / 500), s.cur); };

  // The 29 days before today, as gross sales, for each store. Today is counted from the orders.
  var days = {}; D.STORES.forEach(function (s) { days[s.id] = []; for (var di = 0; di < 29; di++) { var wd = (di + 3) % 7; days[s.id].push(rc(s.wave[0] + s.wave[1] * Math.sin(di * 0.9) + s.wave[2] * Math.cos(di * 0.37) + (wd === 5 || wd === 6 ? s.wave[0] * 0.18 : 0), s.cur)); } });

  var shipsNow = function (o) { return (o.ful === 'new' || o.ful === 'part' || o.ful === 'hold') && (o.pay === 'paid' || o.pay === 'cod' || o.pay === 'partial'); };
  var counted = function (o) { return o.pay === 'paid' || o.pay === 'cod' || o.pay === 'partial' || o.pay === 'disputed' || o.pay === 'refunded'; };
  var one = function (s, T, S) {
    var ov = S.ord || {}; var cur = s.cur;
    var nLive = Math.min(30, Math.floor(T / s.every)); var live = [];
    // Orders made by hand in "New order" take the next number, so an order that comes in later gets the one after it.
    var made = (S.made || []).filter(function (m) { return m.store === s.id; }).sort(function (a, b) { return a.born - b.born; });
    var madeBefore = function (sec) { return made.filter(function (m) { return m.born <= sec; }).length; };
    for (var k = 0; k < nLive; k++) { var L = LIVE[s.id][k % LIVE[s.id].length]; var o = mk(s, s.top + 1 + k + madeBefore((k + 1) * s.every), [L[0], L[1], L[2] === 'cod' ? 'cod' : 'paid', 'new', 0, L[2]], 0); o.born = (k + 1) * s.every; o.isLive = true; live.unshift(o); }
    // A made order holds one line (sku, qty) or many (lines: [[sku, qty]]). "free" is a replacement at no charge, linked to the order it replaces ("of").
    var byHand = made.map(function (m, i) {
      var spec = (m.lines || [[m.sku, m.qty]]).map(function (x) { var p = D.products.filter(function (q) { return q.variants.some(function (v) { return v.sku === x[0]; }); })[0] || D.productsOf([s.id])[0]; var vi = 0; p.variants.forEach(function (v, j) { if (v.sku === x[0]) { vi = j; } }); return [p.id, vi, x[1]]; });
      var paid = m.how === 'cash' || m.free; var hand = m.ship === 'hand';
      var o = mk(s, s.top + 1 + Math.min(30, Math.floor(m.born / s.every)) + i, [D.guest(m.email, s).id, spec, paid ? 'paid' : 'pending', paid ? (hand ? 'delivered' : 'new') : 'none', 0, m.free ? 'free' : (m.how === 'cash' ? 'cash' : (m.how === 'bank' ? 'bank' : 'card')), '', { hand: hand }], 0);
      if (m.free) { o.disc = o.sub; o.ship = 0; o.shipFree = true; o.tax = 0; o.total = 0; o.fee = 0; o.pfee = 0; o.net = 0; o.usd = 0; o.replaces = m.of || ''; }
      o.born = m.born; o.isLive = true; o.byHand = true; o.fromCart = m.cart || ''; return o; });
    var newer = live.concat(byHand).sort(function (a, b) { return b.born - a.born; });
    var rows = newer.concat(D.listed[s.id]).map(function (o) {
      var x = Object.assign({}, o, ov[o.id] || {});
      x.pay = x.pay || o.pay0; x.ful = x.ful || o.ful0; x.refunded = x.refunded === undefined ? o.refunded0 : x.refunded;
      x.ago = o.isLive ? (T - o.born) / 60 : o.ago0 + T / 60; x.fresh = !!o.isLive && T - o.born < 6;
      x.at = o.isLive ? -o.born / 60 : o.ago0; // minutes before the shared start: the moment it was placed, which never drifts
      return x;
    });
    var sum = function (xs, f) { return rc(xs.reduce(function (a, x) { return a + f(x); }, 0), cur); };
    var todayRows = rows.filter(function (o) { return o.ago < NOW_MIN && counted(o); });
    var today = sum(todayRows, function (o) { return o.total; });
    var past = sum(days[s.id], function (v) { return v; });
    var late = rows.filter(shipsNow).filter(function (o) { return o.ago > 2880 || o.ful === 'hold'; });
    var lanes = D.lanes(rows); // the lanes of Fulfilment: the Overview, the menu badge and Orders count the same way
    var prods = D.prodsNow(S).filter(function (p) { return p.store === s.id; });
    // Stock of each variant now: the sample number, plus what was changed by hand, minus what the orders that came in since took.
    // "comm" is what open orders still hold on the shelf, so on hand = avail + comm.
    // A line of a set takes and holds its parts instead, quantity times the count of each part: a set has no units of its own.
    var stk = S.stk || {}; var took = {}, comm = {}; var partsOf = {};
    prods.forEach(function (p) { var b = p.bSet; if (!b || !b.on || !(b.parts || []).length) { return; } p.variants.forEach(function (v) { partsOf[v.sku] = b.parts.map(function (it) { return [it[0], Math.max(1, Math.floor(Number(it[1]) || 1))]; }); }); });
    rows.forEach(function (o) {
      var gone = o.pay === 'failed' || o.pay === 'canceled';
      var open = !gone && (o.ful === 'new' || o.ful === 'hold' || o.ful === 'packed' || o.ful === 'part' || (o.pay === 'pending' && o.ful === 'none'));
      o.lines.forEach(function (l) { var units = partsOf[l.sku] ? partsOf[l.sku].map(function (it) { return [it[0], l.qty * it[1]]; }) : [[l.sku, l.qty]];
        units.forEach(function (u) { if (o.isLive && !gone) { took[u[0]] = (took[u[0]] || 0) + u[1]; } if (open && !l.sent) { comm[u[0]] = (comm[u[0]] || 0) + u[1]; } }); });
    });
    var stock = {};
    prods.forEach(function (p) { p.variants.forEach(function (v) { var avail = Math.max(0, v.stock + (stk[v.sku] || 0) - (took[v.sku] || 0)); var at = D.lowAt(v.sku, S, s.id);
      stock[v.sku] = { avail: avail, comm: comm[v.sku] || 0, onHand: avail + (comm[v.sku] || 0), lowAt: at, state: avail === 0 ? 'out' : (avail <= at ? 'low' : 'ok') }; }); });
    /* a set has no units of its own: it can be sold as often as its parts allow (the editor card "A set of other products") */
    prods.forEach(function (p) { var b = p.bSet; if (!b || !b.on || !(b.parts || []).length) { return; } var n = b.parts.reduce(function (a, it) { var k = stock[it[0]]; return Math.min(a, k ? Math.floor(k.avail / Math.max(1, Math.floor(Number(it[1]) || 1))) : 0); }, 999); p.variants.forEach(function (v) { var k = stock[v.sku]; k.avail = n; k.onHand = n + k.comm; k.state = n === 0 ? 'out' : (n <= k.lowAt ? 'low' : 'ok'); }); });
    var low = [], out = [];
    prods.filter(function (p) { return p.status === 'live'; }).forEach(function (p) { p.variants.forEach(function (v) { var k = stock[v.sku]; var row = { prod: p.id, name: p.name, label: v.label, sku: v.sku, stock: k.avail, lowAt: k.lowAt, sw: v.sw, icon: p.icon, store: s.id }; if (k.state === 'out') { out.push(row); } else if (k.state === 'low') { low.push(row); } }); });
    low.sort(function (a, b) { return a.stock - b.stock; });
    var cartsAll = D.CARTS[s.id].map(function (c, i) { return { id: s.id + '-c' + i, who: c[0], value: c[1], ago: c[2] + T / 60, stage: c[3], mailed: c[4], store: s.id, cur: cur }; });
    var cov = S.cart || {}; var carts = cartsAll.filter(function (c) { var x = cov[c.id] || {}; return !x.gone && !x.won; }); // open: not deleted, not made into an order
    var rt = S.rt || {};
    var returns = D.RETURNS[s.id].map(function (r) { return { id: r[0], order: r[1], why: r[2], state: rt[r[0]] || r[3], ago: r[4] + T / 60, store: s.id }; });
    var paidRows = rows.filter(function (o) { return (o.pay === 'paid' || o.pay === 'partial') && o.method !== 'cod' && o.method !== 'bank'; });
    var month = rc(past + today, cur);
    return { s: s, cur: cur, rows: rows, live: live, nLive: nLive, today: today, ordersToday: rows.filter(function (o) { return o.ago < NOW_MIN; }).length, gross30: month, days: days[s.id].concat([today]),
      orders30: Math.round(past / s.aov) + todayRows.length, ordersTotal: s.base.orders + rows.length, customers: s.base.customers + D.customers.filter(function (c) { return c.store === s.id; }).length,
      toShip: lanes.pick.length + lanes.pack.length, late: late, packed: lanes.packed.length, onWay: lanes.way.length, hold: lanes.hold.length,
      delivered: lanes.done.length, awaiting: rows.filter(function (o) { return o.pay === 'pending'; }).length, failed: rows.filter(function (o) { return o.pay === 'failed'; }).length,
      disputes: rows.filter(function (o) { return o.pay === 'disputed' && !o.answered; }), low: low, out: out, carts: carts, cartsAll: cartsAll, cartValue: sum(carts, function (c) { return c.value; }),
      returns: returns, returnsOpen: returns.filter(function (r) { return r.state === 'requested'; }).length,
      pending: sum(paidRows.filter(function (o) { return o.ago < 2880; }), function (o) { return o.net - o.refunded; }), available: Math.max(0, Math.round((s.base.avail - (((S.payNow || {})[s.id]) || []).reduce(function (a, x) { return a + x.amt; }, 0)) * 100) / 100), // the same sum as D.balance of the Payouts board
      refunded30: sum(rows.filter(function (o) { return o.ago < 43200; }), function (o) { return o.refunded; }),
      stock: stock, prods: prods, feeMonth: rc(month * D.byProv(s.id) * D.PLANS[s.plan].fee / 100, cur), productsLive: prods.filter(function (p) { return p.status === 'live'; }).length, productsAll: prods.length };
  };

  D.sim = function (T, S) {
    S = S || {}; D._S = S; // the shared store of this render, for helpers that are called without it (D.lanes, D.flow)
    var master = S.role !== 'admin'; var site = master ? (S.site || 'kiln') : 'kiln'; var all = site === 'all'; var cloud = S.mode === 'cloud';
    var per = {}; D.STORES.forEach(function (s) { per[s.id] = one(s, T, S); });
    var view = all ? D.STORES.map(function (s) { return per[s.id]; }) : [per[site] || per.kiln];
    var cur = all ? 'USD' : view[0].cur;
    var inView = function (n, c) { return all ? n * D.CUR[c].usd : n; };
    var money = function (f) { return view.reduce(function (a, v) { return a + inView(f(v), v.cur); }, 0); };
    var count = function (f) { return view.reduce(function (a, v) { return a + f(v); }, 0); };
    var list = function (f) { return view.reduce(function (a, v) { return a.concat(f(v)); }, []); };
    var rows = list(function (v) { return v.rows; }).sort(function (a, b) { return a.ago - b.ago; });
    var daysV = []; for (var i = 0; i < 30; i++) { daysV.push(view.reduce(function (a, v) { return a + inView(v.days[i], v.cur); }, 0)); }
    var gross30 = money(function (v) { return v.gross30; }); var orders30 = count(function (v) { return v.orders30; });
    var newest = null; view.forEach(function (v) { if (v.live.length && (!newest || T - v.live[0].born < T - newest.born)) { newest = v.live[0]; } });
    var disputes = list(function (v) { return v.disputes; }); var late = list(function (v) { return v.late; });
    var returnsOpen = count(function (v) { return v.returnsOpen; }); var out = list(function (v) { return v.out; }); var low = list(function (v) { return v.low; });
    var awaiting = count(function (v) { return v.awaiting; }); var nCarts = count(function (v) { return v.carts.length; });
    var f = function (n) { return D.fm(n, cur); };
    var storeRows = D.STORES.map(function (s) { var v = per[s.id]; var plan = D.PLANS[s.plan];
      return { id: s.id, name: s.name, host: s.host, what: s.what, cur: s.cur, langs: s.langs.join(', '), today: D.fm(v.today, s.cur), ordersToday: v.ordersToday, toShip: v.toShip, low: v.low.length + v.out.length, gross30: D.fm(v.gross30, s.cur), provider: s.provider,
        plan: plan.name, planId: s.plan, products: v.productsAll, limit: plan.products, tile: s.tile, ink: s.ink, icon: s.icon, orders: v.ordersTotal }; });
    var v0 = view[0]; var plan0 = D.PLANS[v0.s.plan];
    return {
      site: all ? 'all' : v0.s.id, all: all, cloud: cloud, master: master, cur: cur, f: f, per: per, S: S, store: all ? null : v0.s, ids: view.map(function (v) { return v.s.id; }),
      prods: list(function (v) { return v.prods; }), stockOf: function (sku) { var hit = null; D.STORES.forEach(function (s) { if (per[s.id].stock[sku]) { hit = per[s.id].stock[sku]; } }); return hit || { avail: 0, comm: 0, onHand: 0, lowAt: 5, state: 'out' }; },
      orders: rows, lastNew: newest ? { id: newest.id, no: newest.no, what: newest.lines[0].name + (newest.lines.length > 1 ? ' and ' + (newest.items - newest.lines[0].qty) + ' more' : ''), total: D.fm(newest.total, newest.cur) } : null,
      nLive: count(function (v) { return v.nLive; }),
      today: money(function (v) { return v.today; }), ordersToday: count(function (v) { return v.ordersToday; }), ordersTotal: count(function (v) { return v.ordersTotal; }),
      gross30: gross30, orders30: orders30, avg: gross30 / Math.max(1, orders30), days: daysV, customers: count(function (v) { return v.customers; }),
      returning: Math.round(view.reduce(function (a, v) { return a + v.s.base.returning; }, 0) / view.length),
      toShip: count(function (v) { return v.toShip; }), packed: count(function (v) { return v.packed; }), onWay: count(function (v) { return v.onWay; }), delivered: count(function (v) { return v.delivered; }), hold: count(function (v) { return v.hold; }),
      awaiting: awaiting, failed: count(function (v) { return v.failed; }), late: late, disputes: disputes, low: low, out: out,
      carts: list(function (v) { return v.carts; }), cartsAll: list(function (v) { return v.cartsAll; }), cartValue: money(function (v) { return v.cartValue; }), returns: list(function (v) { return v.returns; }), returnsOpen: returnsOpen,
      pending: money(function (v) { return v.pending; }), available: money(function (v) { return v.available; }), refunded30: money(function (v) { return v.refunded30; }),
      needs: late.length + disputes.length + returnsOpen + (out.length ? 1 : 0) + (nCarts ? 1 : 0) + (awaiting ? 1 : 0),
      menu: { toShip: count(function (v) { return v.toShip; }), products: count(function (v) { return v.productsLive; }) },
      stores: storeRows,
      plan: { id: plan0.id, name: plan0.name, price: plan0.price, note: plan0.note, limit: plan0.products, used: v0.productsAll, fee: plan0.fee, feeMonth: money(function (v) { return v.feeMonth; }), orders30: orders30 },
      siteRows: [['all', 'All stores', '3 stores, seen as master', D.n(D.STORES.reduce(function (a, s) { return a + per[s.id].ordersTotal; }, 0))]].concat(D.STORES.map(function (s) { return [s.id, s.name, s.host + ' · ' + s.cur, D.n(per[s.id].ordersTotal)]; }))
    };
  };
  // An order by its id, in whatever store it is: a link from another store's view still opens it.
  D.order = function (id, sim) {
    var found = null; D.STORES.forEach(function (s) { sim.per[s.id].rows.forEach(function (o) { if (o.id === id) { found = o; } }); });
    if (found && !sim.all && found.store !== sim.site) { found = null; } // an order of another store is never shown inside one store
    return found || sim.orders[0];
  };
  D.itemsText = function (o) { var l = o.lines[0]; return l.name + (l.label !== 'One size' && l.label !== 'One set' ? ', ' + l.label : '') + (l.qty > 1 ? ' × ' + l.qty : ''); };
  // One order as the values a row needs. Every list of orders uses this, so they look and read the same.
  D.orderRow = function (o, H) {
    var c = D.cust(o.cust); var a = H.av(c.name); var s = D.store(o.store); var more = o.lines.length - 1;
    return { id: o.id, no: o.no, name: c.name, email: c.email, place: D.place(c), i: a.i, bg: a.bg, fg: a.fg, items: D.many(o.items, 'item'), first: D.itemsText(o), more: more > 0 ? '+' + more + ' more' : '', hasMore: more > 0,
      thumbs: o.lines.slice(0, 3).map(function (l) { return { bg: l.sw, fg: D.inkOn(l.sw), icon: H.P[l.icon] || H.P.box, tip: l.name + ', ' + l.label }; }),
      total: D.fm(o.total, o.cur), pay: D.PAY[o.pay] || D.PAY.paid, ful: D.FUL[o.ful] || D.FUL.none, payKey: o.pay, fulKey: o.ful, when: D.ago(o.ago), method: D.METHOD[o.method] || 'Card', coupon: o.coupon, hasCoupon: !!o.coupon,
      store: s.name, hasGift: !!o.gift, an: o.fresh ? 'mk-new 2.4s ease-out' : 'none', go: H.go({ order: o.id }), text: (o.no + ' ' + c.name + ' ' + c.email + ' ' + c.city + ' ' + o.lines.map(function (l) { return l.name + ' ' + l.sku; }).join(' ')).toLowerCase() };
  };
  D.search = function (q, sim) {
    q = q.toLowerCase(); var out = []; var ids = sim.all ? D.STORES.map(function (s) { return s.id; }) : [sim.site];
    sim.orders.forEach(function (o) { if (o.no.toLowerCase().indexOf(q) >= 0) { out.push({ kind: 'Order', name: o.no, sub: D.cust(o.cust).name + ' · ' + D.itemsText(o), file: 'Order', icon: 'receipt', sel: { order: o.id } }); } });
    D.customers.forEach(function (c) { if (ids.indexOf(c.store) >= 0 && (c.name + ' ' + c.email + ' ' + c.local).toLowerCase().indexOf(q) >= 0) { var last = sim.orders.filter(function (o) { return o.cust === c.id; })[0]; out.push({ kind: 'Customer', name: c.name, sub: c.email + (last ? ' · last order ' + last.no : ''), file: 'Customer', icon: 'user', sel: { customer: c.id } }); } });
    sim.prods.forEach(function (p) { if ((p.name + ' ' + (p.local || '') + ' ' + p.variants.map(function (v) { return v.sku; }).join(' ')).toLowerCase().indexOf(q) >= 0) { out.push({ kind: 'Product', name: p.name, sub: D.many(p.variants.length, 'variant') + ' · ' + D.store(p.store).name, file: 'Product', icon: p.icon, sel: { product: p.id } }); } });
    return out.slice(0, 7);
  };
  D.bell = function (sim) {
    var out = [];
    sim.disputes.forEach(function (o) { out.push({ t: 'A dispute needs your answer', n: o.no + ' · ' + D.fm(o.total, o.cur) + ' is held by the bank', time: '6 d left', dot: R, file: 'Order', sel: { order: o.id } }); });
    sim.late.forEach(function (o) { out.push({ t: o.ful === 'hold' ? o.no + ' is on hold' : (o.ful === 'part' ? o.no + ' is partly shipped' : o.no + ' waits to be shipped'), n: o.ful === 'hold' ? o.hold : (o.ful === 'part' ? 'The buyer still waits for the rest' : 'Paid ' + D.ago(o.ago) + ', not packed yet'), time: D.ago(o.ago).replace(' ago', ''), dot: A, file: 'Order', sel: { order: o.id } }); });
    sim.returns.filter(function (r) { return r.state === 'requested'; }).forEach(function (r) { out.push({ t: 'A buyer wants to send something back', n: D.order(r.order, sim).no + ' · ' + r.why, time: D.ago(r.ago).replace(' ago', ''), dot: A, file: 'Return', sel: { ret: r.id } }); });
    if (sim.out.length) { out.push({ t: D.many(sim.out.length, 'variant') + ' sold out', n: sim.out.slice(0, 2).map(function (v) { return v.name + ', ' + v.label; }).join(' · '), time: '', dot: R, file: 'Stock', sel: {}, hint: { tab: 'out' } }); }
    if (sim.awaiting) { out.push({ t: D.many(sim.awaiting, 'order') + (sim.awaiting === 1 ? ' waits' : ' wait') + ' for the payment', n: 'Nothing ships before the money arrives', time: '', dot: A, file: 'Orders', sel: {}, hint: { tab: 'pending' } }); }
    var oc = D.cartStats(sim, sim.S); if (oc.open.length) { out.push({ t: D.many(oc.open.length, 'cart') + (oc.open.length === 1 ? ' was left' : ' were left'), n: 'Worth ' + sim.f(oc.openValue) + ' in all', time: '', dot: I, file: 'Carts', sel: {} }); }
    if (!out.length) { out.push({ t: 'Nothing needs you', n: 'Orders, stock and payments are fine', time: '', dot: G, file: 'Main', sel: {}, none: true }); }
    return out;
  };
  // The form of an order made by hand. Overview and Orders open the same one.
  D.newOrderForm = function (H) {
    var sim = H.sim; var all = sim.all; var open = H.st && H.st.form && H.st.form.id === 'newOrder'; var fv = (open && H.st.fv) || {};
    var stores = sim.master ? D.STORES : [D.store('kiln')]; var sid = fv.store || (all ? 'kiln' : sim.site); var st = D.store(sid);
    var left = function (v) { return sim.per[sid].stock[v.sku] ? sim.per[sid].stock[v.sku].avail : 0; };
    var vars = [].concat.apply([], D.products.filter(function (p) { return p.store === sid && (D.prodNow(p.id, H.S) || {}).status === 'live'; }).map(function (p) { return p.variants.filter(function (v) { return left(v) > 0; }).map(function (v) { return { sku: v.sku, stock: left(v), text: p.name + ', ' + v.label + ' · ' + D.fm(v.price, st.cur) + ' · ' + left(v) + ' in stock' }; }); }));
    var bySku = function (sku) { return vars.filter(function (v) { return v.sku === sku; })[0]; };
    return { title: 'New order', sub: 'For a sale made by phone, at a market or by message. It gets the next number of ' + st.name + ' and shows in Orders like any order.', icon: 'receipt', w: 680, submit: 'Create the order',
      fields: [{ k: 'store', label: 'Store', kind: 'select', req: true, val: all ? 'kiln' : sim.site, opts: stores.map(function (s) { return [s.id, s.name + ' · ' + s.cur]; }), help: sim.master ? 'A master picks the store. The products below are the ones of this store.' : 'You are an admin of this store only.' },
        { k: 'email', label: 'Buyer email', req: true, len: 80, ph: 'name@example.com', check: function (v) { return /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(v) ? '' : 'This does not look like an email.'; } },
        { k: 'what', label: 'Product and variant', kind: 'select', req: true, span: 2, val: '', opts: [['', 'Choose a variant of ' + st.name]].concat(vars.map(function (v) { return [v.sku, v.text]; })), help: 'Only variants in stock are listed, with prices in ' + st.cur + '.',
          check: function (v) { return bySku(v) ? '' : 'Choose a variant of ' + st.name.replace(/\.$/, '') + '.'; } },
        { k: 'qty', label: 'Quantity', kind: 'num', req: true, min: 1, max: 999, val: 1, check: function (v, vals) { var n = Number(v); var x = bySku(vals.what); if (Math.floor(n) !== n) { return 'A whole number is needed.'; } return x && n > x.stock ? 'Only ' + x.stock + ' in stock.' : ''; } },
        { k: 'how', label: 'Paid by', kind: 'select', val: 'cash', opts: [['cash', 'Cash, it is paid'], ['bank', 'Bank transfer, mark as paid later'], ['link', 'Send a payment link']] },
        { k: 'ship', label: 'Delivery', kind: 'seg', val: 'ship', cols: 2, opts: [['ship', 'Ship it', 'Uses the rates of the store'], ['hand', 'Handed over', 'Nothing to ship']] },
        { k: 'send', label: 'Email the receipt', kind: 'toggle', val: true, note: 'Off creates the order quietly.' }],
      done: function (v) {
        D.makeOrder(H, { store: v.store, email: v.email.trim(), sku: v.what, qty: Number(v.qty), how: v.how, ship: v.ship });
        H.toast('The order for ' + v.email + ' is created in ' + D.store(v.store).name.replace(/\.$/, '') + (v.send ? ' and the receipt is sent.' : '.') + ' It is at the top of Orders.', { tone: 'ok', href: 'Orders.dc.html', linkText: 'Open the orders' }); } };
  };
  // Every order made in the admin goes through here: New order, a replacement after a return or a lost parcel, a cart made into an order.
  // It returns the undo, which takes the order away again.
  D.makeOrder = function (H, m) {
    var was = H.now().made; var row = Object.assign({ born: H.T }, m);
    H.put({ made: (was || []).concat([row]) });
    return function () { H.swap({ made: was }); };
  };
  // Where each store sits: the address a parcel leaves from.
  (function () { var at = { kiln: ['Portland', 'the United States'], matcha: ['Kyoto', 'Japan'], dar: ['Dubai', 'the United Arab Emirates'] }; D.STORES.forEach(function (s) { s.city = at[s.id][0]; s.country = at[s.id][1]; }); })();
  /*%%MORE_DATA%%*/
  return D;
}
