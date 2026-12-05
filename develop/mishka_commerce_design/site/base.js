// What every page shares: the icons, the one sample world (makeData) and the shared behaviour
// (the clock, the store that all pages share, the menu, forms, drawers, questions, toasts).
window.MkBase = class MkBase extends DCLogic {
  icons() { return this._ic || (this._ic = {"plus": "M12 5v14M5 12h14", "play": "M7 4.5l12 7.5-12 7.5z", "pause": "M8 5v14M16 5v14", "check": "M5 12.5l4.5 4.5L19 7.5", "checkc": "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM8.5 12.5l2.5 2.5 4.5-5", "x": "M6 6l12 12M18 6L6 18", "chevd": "M6 9l6 6 6-6", "chevr": "M9 6l6 6-6 6", "back": "M15 6l-6 6 6 6", "search": "M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM16.5 16.5L20 20", "edit": "M4 20h4L19 9l-4-4L4 16zM13.5 6.5l4 4", "trash": "M5 7h14M9 7V4h6v3M7 7l1 13h8l1-13", "eye": "M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z", "copy": "M9 9h11v11H9zM5 15H4V4h11v1", "bolt": "M13 2L4 14h7l-1 8 9-12h-7z", "flow": "M5 4h5v5H5zM14 15h5v5h-5zM7.5 9v3.5a2 2 0 0 0 2 2H14", "user": "M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4 21a8 8 0 0 1 16 0", "users": "M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7zM2.5 20a6.5 6.5 0 0 1 13 0M16 4.5a3.5 3.5 0 0 1 0 6.5M18 14.500a6.500 6.500 0 0 1 3.500 5.500", "bot": "M12 3v3M6 6h12a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2zM9 11v2M15 11v2", "spark": "M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8zM19 16l.8 2.2L22 19l-2.2.8L19 22l-.8-2.2L16 19l2.2-.8z", "data": "M4 6c0-1.7 3.6-3 8-3s8 1.3 8 3-3.6 3-8 3-8-1.3-8-3zM4 6v12c0 1.7 3.6 3 8 3s8-1.3 8-3V6M4 12c0 1.7 3.6 3 8 3s8-1.3 8-3", "plug": "M9 3v5M15 3v5M6 8h12v3a6 6 0 0 1-12 0zM12 17v4", "shield": "M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z", "key": "M15 4a5 5 0 1 0 1.400 9.800L21 18.500V21h-2.500v-2H16v-2h-1.500l-2-2A5 5 0 0 0 15 4zM16.500 8.500h.010", "grid": "M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z", "list": "M4 6h16M4 12h16M4 18h16", "doc": "M7 3h7l5 5v13H7zM14 3v5h5", "book": "M12 6c-2-1.5-5-2-8-1.5v13c3-.5 6 0 8 1.5 2-1.5 5-2 8-1.5v-13c-3-.5-6 0-8 1.5zM12 6v13", "globe": "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM3 12h18M12 3c3 3.5 3 14.5 0 18M12 3c-3 3.5-3 14.5 0 18", "code": "M8 8l-4 4 4 4M16 8l4 4-4 4M13.5 5l-3 14", "clock": "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 7v5l3 2", "cal": "M5 6h14v14H5zM5 10h14M9 4v4M15 4v4", "chat": "M4 5h16v11H9l-5 4z", "send": "M4 12l16-8-6 16-3-7z", "link": "M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1", "loop": "M4 12a8 8 0 0 1 14-5.3L20 9M20 4v5h-5M20 12a8 8 0 0 1-14 5.3L4 15M4 20v-5h5", "branch": "M6 3v18M18 21v-6a4 4 0 0 0-4-4H6", "laptop": "M5 5h14v10H5zM2 19h20", "server": "M4 4h16v6H4zM4 14h16v6H4zM8 7h.01M8 17h.01", "beaker": "M9 3h6M10 3v6l-5 9a2 2 0 0 0 1.8 3h10.4a2 2 0 0 0 1.8-3l-5-9V3M7.5 15h9", "trend": "M4 16l5-5 4 4 7-8M15 7h5v5", "coin": "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM9 9.500h4.500a2 2 0 0 1 0 4H10a2 2 0 0 0 0 4h5M12 7v2.500M12 17v-1", "dots": "M5 12h.01M12 12h.01M19 12h.01", "filter": "M4 5h16l-6 8v6l-4-2v-4z", "pulse": "M3 12h4l2-6 4 12 3-9 2 3h3", "warn": "M12 4l9 15H3zM12 10v4M12 17h.01", "cog": "M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.1 2.1M16.3 16.3l2.1 2.1M5.6 18.4l2.1-2.1M16.3 7.7l2.1-2.1", "git": "M6 4v12M6 16a2 2 0 1 0 0 4 2 2 0 0 0 0-4zM18 8a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM18 8c0 5-12 3-12 8", "bell": "M6 16v-5a6 6 0 1 1 12 0v5l2 2H4zM10 20a2 2 0 0 0 4 0", "moon": "M20 14A8 8 0 1 1 10 4a6.5 6.5 0 0 0 10 10z", "menu": "M4 7h16M4 12h16M4 17h16", "more": "M12 6h.01M12 12h.01M12 18h.01", "refresh": "M20 11a8 8 0 1 0-2.3 5.7M20 4v7h-7", "stop": "M7 7h10v10H7z", "lock": "M6 11h12v9H6zM9 11V8a3 3 0 0 1 6 0v3", "tag": "M4 4h8l8 8-8 8-8-8zM8.5 8.5h.01", "layers": "M12 3l9 5-9 5-9-5zM3 13l9 5 9-5M3 17l9 5 9-5", "flag": "M5 21V4h11l-2 4 2 4H5", "star": "M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.100L3.200 9.500l6.100-.900z", "mail": "M4 6h16v12H4zM4 7l8 6 8-6", "inbox": "M4 13l3-8h10l3 8v6H4zM4 13h5l1 2h4l1-2h5", "hash": "M9 4L7 20M17 4l-2 16M4 9h16M3 15h16", "undo": "M9 7L4 12l5 5M4 12h10a6 6 0 0 1 0 12", "ext": "M14 4h6v6M20 4l-9 9M18 14v6H4V6h6", "info": "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 11v5M12 8h.01", "target": "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 16a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM12 12h.01", "wand": "M5 19L16 8l-2-2L3 17zM14 4v2M19 9h2M17.500 3.500l-1 1M20.500 12.500l-1-1", "folder": "M3 6h6l2 2h10v11H3z", "home": "M3 11l9-7 9 7M5 9.500V20h5v-6h4v6h5V9.500", "history": "M4 12a8 8 0 1 0 2.500-5.800L4 8.500M4 4v4.500h4.500M12 8v4l3 2", "sliders": "M5 6h8M17 6h2M5 12h2M11 12h8M5 18h10M19 18h0M15 4v4M9 10v4M17 16v4", "phone": "M8 3h8a1 1 0 0 1 1 1v16a1 1 0 0 1-1 1H8a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1zM11 18h2", "upload": "M12 16V5M7 9l5-5 5 5M5 19h14", "download": "M12 4v11M7 11l5 5 5-5M5 19h14", "sandbox": "M4 8l8-4 8 4v8l-8 4-8-4zM4 8l8 4 8-4M12 12v8", "route": "M6 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM18 9a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM8 17h5a3 3 0 0 0 3-3v-1a3 3 0 0 0-3-3h-2a3 3 0 0 1-3-3h8", "at": "M12 16a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM16 8v5a2.500 2.500 0 0 0 5 0v-1a9 9 0 1 0-4 7.500", "split": "M5 4v6a4 4 0 0 0 4 4h6a4 4 0 0 1 4 4v2M5 20v-6", "sun": "M12 16a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM12 3v2M12 19v2M3 12h2M19 12h2M5.600 5.600L7 7M17 17l1.400 1.400M5.600 18.400L7 17M17 7l1.400-1.400", "swap": "M7 20V4M3 8l4-4 4 4M17 4v16M13 16l4 4 4-4", "pin": "M12 21s7-6.200 7-11a7 7 0 1 0-14 0c0 4.800 7 11 7 11zM12 12.500a2.500 2.500 0 1 0 0-5 2.500 2.500 0 0 0 0 5z", "layout": "M4 5h7v6H4zM4 14h7v5H4zM14 5h6v14h-6z", "photo": "M4 5h16v14H4zM4 15l4-4 4 4 3-3 5 5", "brush": "M15 4l5 5-9 9H6v-5zM13 6l5 5", "lang": "M4 6h9M8.500 4v2c0 4-2 7-4.500 8.500M6 10c1 2.500 3 4 5.500 5M13 20l4-9 4 9M14.300 17h5.400", "docs": "M8 3h8l4 4v10H8zM16 3v4h4M4 7v14h12", "cart": "M3 4h2l2.4 11h10.2L20 7H6.2M9 20a1 1 0 1 0 0-2 1 1 0 0 0 0 2zM17 20a1 1 0 1 0 0-2 1 1 0 0 0 0 2z", "box": "M21 8l-9-5-9 5v8l9 5 9-5zM3 8l9 5 9-5M12 13v8", "card": "M3 6h18v12H3zM3 10h18M7 15h4", "receipt": "M6 3h12v18l-3-2-3 2-3-2-3 2zM9 8h6M9 12h6", "percent": "M19 5L5 19M7.5 9a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM16.5 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4z", "file": "M14 3H6v18h12V7zM14 3v4h4", "bank": "M3 10l9-6 9 6M5 10v8M9.5 10v8M14.5 10v8M19 10v8M3 20h18", "gavel": "M14 4l6 6M11 7l6 6M12.5 5.5l-6 6 6 6 6-6M4 21h9", "cup": "M5 8h11v6a5 5 0 0 1-5 5h-1a5 5 0 0 1-5-5zM16 10h1.5a2.5 2.5 0 0 1 0 5H16M8 4v1.5M11.5 4v1.5", "bowl": "M3 11h18a9 9 0 0 1-18 0zM9 20h6M9 7c0-1.5 1.5-1.5 1.5-3M13.5 7c0-1.5 1.5-1.5 1.5-3", "truck": "M3 6h11v10H3zM14 9h4l3 3.5V16h-7zM7 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM17.5 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4z", "store": "M4 9l1.5-5h13L20 9M5 9v11h14V9M4 9a2.7 2.7 0 0 0 5.3 0 2.7 2.7 0 0 0 5.4 0A2.7 2.7 0 0 0 20 9M10 20v-6h4v6", "puzzle": "M10 4a2 2 0 1 1 4 0v2h4v4h-1.5a2 2 0 1 0 0 4H18v5h-5v-1.5a2 2 0 1 0-4 0V20H5v-5h1.5a2 2 0 1 0 0-4H5V6h5z", "vase": "M9 3h6M10 3v3c-3 2-4 5-4 8a6 6 0 0 0 12 0c0-3-1-6-4-8V3", "leaf": "M5 19c0-8 5-14 14-14 0 9-6 14-14 14zM5 19c3-5 6-7 10-9", "print": "M7 8V4h10v4M6 17H4v-7h16v7h-2M7 14h10v6H7z", "cloud": "M7 18a4 4 0 0 1-.6-7.95A6 6 0 0 1 18 9.5a4.2 4.2 0 0 1-.5 8.5z", "plate": "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 16.5a4.5 4.5 0 1 0 0-9 4.5 4.5 0 0 0 0 9z", "pot": "M6 9h10v7a4 4 0 0 1-4 4h-2a4 4 0 0 1-4-4zM16 11h2a2 2 0 0 1 0 4h-2M6 12L3 9M9 9V7h4v2M11 7V5", "gift": "M20 12v9H4v-9M2 7h20v5H2zM12 21V7M12 7H7.5a2.5 2.5 0 110-5C11 2 12 7 12 7zM12 7h4.5a2.5 2.5 0 100-5C13 2 12 7 12 7z", "grip": "M9 6h.01M15 6h.01M9 12h.01M15 12h.01M9 18h.01M15 18h.01", "chevl": "M15 6l-6 6 6 6"}); }
  // One sample world for every page of the Mishka Commerce design: one install of an agency with three stores.
// Names and numbers must agree across pages, so they live here. makeData() is called once per page;
// D.sim(T, S) gives the live values T seconds after the shared start, for the store (or all stores) that is picked.
// A total is always BASE (what happened before the rows that are drawn) plus the rows, counted here and nowhere else.
makeData() {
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
    // Buyers and offers, what was added later: store credit, merged buyers, tax numbers, privacy, gift cards, many codes at once, the cart reminder rule.
  // The boards Customers, Customer, Segments, Discounts, Discount, Carts and Cart read this file. The orders boards read D.creditBase (and may read D.creditOf).
  // Shared store:
  //   credit {customerId: number}        what the boards changed on a balance, shared with the orders boards (a refund kept as credit adds to it)
  //   cCredit {customerId: [{n, src, why, at}]}   the changes made on Customer, for the short history
  //   cust {customerId: {taxfree, taxno, taxwhy, taxat}}   no tax on their orders (the same leaf as the phone board), the tax number, why no tax is charged and since when
  //   cust {idThatWent: {merged, mergedHow: {moved, name, email, at}}}   merged is the buyer that stays (the same leaf as the phone board); mergedHow says what moved over and what was kept
  //   cust {customerId: {erasing, erasedWhy, erasedAt}}   the person is erased (erasing is the same leaf as the phone board), with why and when
  //   cPriv {customerId: {sent: {why, at}}}   their data was sent to them
  //   cGift {cardId: {off}} and cGiftNew [cards]   gift cards of the plugin Gift cards
  //   cRemind {first, code}              when the first cart reminder goes and whether the second carries a code; one per store, like cartRules (the runtime keeps both as name@store)
  // A discount keeps `batch` {prefix, n} and `together` in its own record (disc {id: {...}}, newDiscs).

  // ---- Store credit: a balance the buyer spends at the checkout before the card. Amounts are in the money of the store of the buyer.
  // id: [[amount, where it came from, why, days ago]]
  D.CREDIT_BASE = { zoe: [[25, 'gift', 'A thank you for the order of the whole studio.', 21]], haruka: [[1500, 'gesture', 'Sorry for a parcel that came a week late.', 9]], layla: [[60, 'refund', 'A bag of beans arrived open. Kept as credit, not sent back to the card.', 34]] };
  D.CREDIT_SRC = { refund: ['A refund', 'undo', 'warn'], gesture: ['A gesture', 'chat', 'info'], gift: ['A gift', 'gift', 'ok'], taken: ['Taken away', 'x', 'bad'], merge: ['A merged account', 'link', 'mute'], order: ['A refund on an order', 'undo', 'warn'], spent: ['Spent on an order', 'cart', 'mute'] };
  D.creditBase = function (customerId) { return (D.CREDIT_BASE[customerId] || []).reduce(function (a, x) { return a + x[0]; }, 0); };
  D.creditOf = function (S, customerId) { return Math.round((D.creditBase(customerId) + ((((S || {}).credit) || {})[customerId] || 0)) * 100) / 100; };
  // Store credit changed by hand is final: the buyer gets an email by the CMS mailer, so there is no Undo. To correct it, the credit is changed again.
  D.CREDIT_FIX = 'To correct it, change the credit again.';
  D.creditSet = function (H, customerId, n, src, why) { var now = H.now(); var p = { credit: {}, cCredit: {} }; p.credit[customerId] = Math.round((((now.credit || {})[customerId] || 0) + n) * 100) / 100;
    p.cCredit[customerId] = ((now.cCredit || {})[customerId] || []).concat([{ n: n, src: src, why: why, at: Date.now() }]); H.put(p); };
  D.creditAsk = function (title, who, ok, tone, then) { return { title: title, text: who + ' gets an email by the CMS mailer. ' + D.CREDIT_FIX + ' This cannot be taken back.', ok: ok, tone: tone, then: then }; };
  // The history of a balance, newest first. A change made on another board (a refund kept as credit, credit spent on an order) is one line of its own.
  D.creditLog = function (S, customerId) { S = S || {}; var made = ((S.cCredit || {})[customerId] || []); var here = made.reduce(function (a, x) { return a + x.n; }, 0); var other = Math.round((((S.credit || {})[customerId] || 0) - here) * 100) / 100;
    var out = made.map(function (x) { return { n: x.n, src: x.src, why: x.why, ago: Math.max(0, (Date.now() - x.at) / 60000) }; });
    if (other) { out.push({ n: other, src: other > 0 ? 'order' : 'spent', why: other > 0 ? 'Kept as store credit, not sent back to the card. Made on an order or a return.' : 'Paid at the checkout with the balance, or taken back on an order.', ago: 0 }); }
    return out.concat((D.CREDIT_BASE[customerId] || []).map(function (x) { return { n: x[0], src: x[1], why: x[2], ago: x[3] * 1440 }; })).sort(function (a, b) { return a.ago - b.ago; }); };

  // ---- Tax number of a business buyer, and buyers who are charged no tax. The check follows the country of the buyer.
  D.TAX_NO = { US: [/^\d{2}-?\d{7}$/, 'An EIN has 9 digits, such as 12-3456789.'], CA: [/^\d{9}(RT\d{4})?$/, 'A business number has 9 digits, such as 123456789.'], JP: [/^T?\d{13}$/, '13 digits, such as T1234567890123.'],
    AE: [/^\d{15}$/, 'A TRN has 15 digits.'], SA: [/^3\d{14}$/, '15 digits that start with 3.'], NO: [/^(NO)?\d{9}(MVA)?$/, '9 digits, such as NO123456789MVA.'] };
  D.taxNoCheck = function (cc) { return function (v) { var t = String(v).toUpperCase().replace(/\s/g, ''); var k = D.TAX_NO[cc]; if (k) { return k[0].test(t) ? '' : k[1]; }
    return /^[A-Z]{2}[0-9A-Z]{6,12}$/.test(t) ? '' : 'Two letters of the country, then 6 to 12 digits or letters, such as DE123456789.'; }; };
  D.taxNoHint = function (cc) { return (D.TAX_NO[cc] || [0, 'Two letters of the country, then 6 to 12 digits or letters, such as DE123456789.'])[1]; };
  D.TAX_BASE = { sofia: '123456789', lukas: 'DE811234567', layla: '100234567800003' };
  D.taxOf = function (S, customerId) { S = S || {}; var x = (S.cust || {})[customerId] || {}; var free = !!x.taxfree;
    return { no: x.taxno !== undefined ? x.taxno : (D.TAX_BASE[customerId] || ''), free: free, why: free ? (x.taxwhy || '') : '', at: free ? (x.taxat || 0) : 0 }; };

  // ---- The buyers as the boards show them: D.custRows with the merges and the erased people applied.
  // A buyer that was merged into another one leaves the list; the one that stays carries the orders and addresses that moved over.
  // An erased person keeps the row for the books, with no name, email or address.
  D.MERGE_MOVES = [['orders', 'Orders'], ['addr', 'Addresses'], ['notes', 'Notes and tags'], ['credit', 'Store credit']];
  D.buyersNow = function (sim, S) { S = S || {}; var cu = S.cust || {}; var howOf = function (id) { return (cu[id] || {}).mergedHow || {}; }; var rows = D.custRows(sim, S); var by = {}; rows.forEach(function (r) { by[r.id] = r; r.emails = [r.c.email]; r.ids = [r.id]; r.merged = []; r.addr2 = []; r.erased = null; });
    var grp = function (n, last) { return n === 0 ? 'none' : (n >= 7 ? 'best' : (last > 45 * 1440 && n >= 2 ? 'risk' : (n >= 2 ? 'back' : 'fresh'))); };
    rows.filter(function (r) { return (cu[r.id] || {}).merged; }).sort(function (a, b) { return (howOf(a.id).at || 0) - (howOf(b.id).at || 0); }).forEach(function (g) { var k = by[cu[g.id].merged]; if (!k || k === g || k.store !== g.store) { return; }
      var how = howOf(g.id); var mv = how.moved || D.MERGE_MOVES.map(function (x) { return x[0]; }); var has = function (x) { return mv.indexOf(x) >= 0; };
      k.c = Object.assign({}, k.c, { name: how.name || k.c.name, email: how.email || k.c.email, local: how.name && how.name !== k.c.name ? (g.c.local || '') : k.c.local });
      k.emails = k.emails.concat(g.emails); k.ids = k.ids.concat(g.ids); k.merged = k.merged.concat(g.merged, [{ id: g.id, name: g.c.name, email: g.c.email, guest: g.guest, n: g.n, at: how.at || 0 }]);
      if (has('orders')) { k.orders = k.orders.concat(g.orders); k.n += g.n; k.spent += g.spent; k.avg = k.n ? k.spent / k.n : 0; k.last = k.last < 0 ? g.last : (g.last < 0 ? k.last : Math.min(k.last, g.last)); k.group = grp(k.n, k.last);
        if (g.since > k.since) { k.since = g.since; k.c = Object.assign({}, k.c, { since: g.since }); } }
      if (has('addr') && g.c.street && g.c.street !== k.c.street && !/^No address/.test(g.c.street)) { k.addr2 = k.addr2.concat(g.addr2, [g.c.street + ', ' + g.c.city + (g.c.zip ? ' ' + g.c.zip : '')]); }
      k.guest = k.guest && g.guest; delete by[g.id]; });
    return rows.filter(function (r) { return by[r.id]; }).map(function (r) { var x = cu[r.id] || {}; if (!x.erasing) { return r; }
      r.erased = { why: x.erasedWhy || '', at: x.erasedAt || 0 }; r.was = r.c.name; r.c = Object.assign({}, r.c, { name: 'Erased buyer', email: '', street: '', city: '', region: '', zip: '', local: '' }); r.emails = []; r.mail = false; r.tags = []; r.note = ''; r.addr2 = []; return r; }); };
  // The buyer a page was asked for, also when that account was merged into another one since.
  D.buyerId = function (S, id) { var cu = (S || {}).cust || {}; var n = 0; while (id && (cu[id] || {}).merged && n < 9) { id = cu[id].merged; n++; } return id; };

  // ---- Gift cards, of the plugin Gift cards (D.plugOn(S, storeId, 'giftcards')). value, what is left, who bought it (a buyer id), who it is for, days ago
  D.GIFT_BASE = { kiln: [[50, 12.5, 'maya', 'jonah.reed@example.com', 16], [100, 100, 'daniel', 'ife.okafor@example.com', 4], [25, 0, 'hannah', 'ruth.cohen@example.com', 40]],
    matcha: [[5000, 5000, 'ren', 'aya.t@example.jp', 6], [3000, 800, 'yui', 'mio.nakamura@example.jp', 27]], dar: [[200, 200, 'khalid', 'huda.rahman@example.ae', 3], [100, 35, 'layla', 'sara.m@example.ae', 22]] };
  D.GIFT_MIN = { USD: 5, JPY: 500, AED: 20 };
  D.codeOf = function (seed, len) { var A = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; var h = 7; var s = ''; for (var i = 0; i < String(seed).length; i++) { h = (h * 31 + String(seed).charCodeAt(i)) % 2147483647; }
    for (var j = 0; j < len; j++) { h = (h * 48271 + 11) % 2147483647; s += A.charAt(h % A.length); } return s; };
  D.giftsNow = function (sim, S) { S = S || {}; var ch = S.cGift || {}; var out = [];
    sim.ids.forEach(function (sid) { if (!D.plugOn(S, sid, 'giftcards')) { return; } var s = D.store(sid);
      D.GIFT_BASE[sid].map(function (g, i) { return { id: sid + '-g' + i, store: sid, value: g[0], left: g[1], by: g[2], to: g[3], ago: g[4] * 1440, note: '' }; })
        .concat((S.cGiftNew || []).filter(function (g) { return g.store === sid; }).map(function (g) { return Object.assign({}, g, { by: '', ago: Math.max(0, (Date.now() - g.at) / 60000), made: true }); }))
        .forEach(function (g) { var off = !!(ch[g.id] || {}).off; out.push(Object.assign(g, { cur: s.cur, code: s.prefix + '-' + D.codeOf(g.id, 4) + '-' + D.codeOf(g.id + g.to, 4), off: off, state: off ? 'off' : (g.left <= 0 ? 'used' : 'on') })); }); });
    return out.sort(function (a, b) { return a.ago - b.ago; }); };

  // ---- Many codes at once: one discount, a batch of single codes with a prefix, each good for one order.
  D.BATCH_MAX = 5000;
  D.BATCH_BASE = { thanks: { prefix: 'THANKS', n: 100 } };
  D.batchOf = function (d) { return d.batch !== undefined ? (d.batch || null) : (d.made ? null : (D.BATCH_BASE[String(d.id).split('-').pop()] || null)); };
  D.batchCode = function (prefix, i) { return prefix + '-' + D.codeOf(prefix + ':' + i, 6); };
  // ---- Can a discount be used together with others: nothing else, delivery discounts, any other discount.
  D.WITH = { none: ['Nothing else', 'With it in the cart no other discount counts'], ship: ['Delivery discounts', 'Free delivery still counts next to it'], any: ['Any other discount', 'A second code or an automatic one counts too'] };
  D.WITH_BASE = { welcome: 'ship', studio: 'ship', free: 'any' };
  D.withOf = function (d) { return D.WITH[d.together] ? d.together : (d.made ? 'none' : (D.WITH_BASE[String(d.id).split('-').pop()] || 'none')); };

  // ---- The cart reminder rule: when the first one goes, and whether the second one carries a code. The switches themselves are cartRules (r1, r2, r3).
  D.REMIND_FIRST = [['h1', '1 hour', 'After 1 hour', 'After 24 hours'], ['h4', '4 hours', 'After 4 hours', 'After 24 hours'], ['d1', 'A day', 'After a day', 'After 2 days']];
  D.remindNow = function (S) { var x = (S || {}).cRemind || {}; var f = D.REMIND_FIRST.filter(function (r) { return r[0] === x.first; })[0] || D.REMIND_FIRST[0];
    return { first: f[0], firstWord: f[1].toLowerCase(), firstT: f[2], secondT: f[3], code: x.code !== false }; };

  // ---- Merge two buyers, one form for Customers (two ticked rows) and Customer ("Merge with…", where the other one is picked in the form).
  // a: the first buyer, b: the second one or null (then the form asks), rows: D.buyersNow, after: what the board does once it is merged.
  D.mergeForm = function (H, rows, a, b, after) { if (!a) { return null; } var fv = H.st && H.st.form && H.st.form.id === 'merge' ? (H.st.fv || {}) : {}; var ask = !b; var s = D.store(a.store); var sn = s.name.replace(/\.$/, '');
    var others = rows.filter(function (r) { return r.id !== a.id && r.store === a.store && !r.erased; });
    var like = others.filter(function (r) { return r.c.name === a.c.name || (r.c.street === a.c.street && r.c.city === a.c.city && !/^No address/.test(r.c.street)); })[0] || others.filter(function (r) { return r.guest !== a.guest; })[0] || others[0];
    if (ask) { b = others.filter(function (r) { return r.id === fv.other; })[0] || like; } if (!b) { return null; }
    var keepDef = a.guest && !b.guest ? 'b' : (b.guest && !a.guest ? 'a' : (!ask && b.n > a.n ? 'b' : 'a')); /* the one with an account stays; on Customer, the buyer of the page */ var keep = fv.keep || keepDef; var stay = keep === 'b' ? b : a; var go = keep === 'b' ? a : b;
    var what = function (r) { return r.c.email + ' · ' + (r.guest ? 'bought as a guest' : 'has an account') + ' · ' + D.many(r.n, 'order'); };
    return { title: 'Merge two customers', sub: 'In ' + sn + '. One buyer is left, with everything you move over. The other sign-in stops working. This cannot be taken back.', icon: 'link', w: 660, submit: 'Merge', busy: 'Merging…',
      fields: (ask ? [{ k: 'other', label: 'Merge ' + a.c.name + ' with', kind: 'select', req: true, val: b.id, span: 2, opts: others.map(function (r) { return [r.id, r.c.name + ' · ' + r.c.email + (r.guest ? ' · guest' : '')]; }), help: 'The buyers of ' + sn + ': a customer belongs to one store.' }] : []).concat([
        { k: 'usual', kind: 'info', span: 2, label: 'The usual case: the same person bought once as a guest and once with an account. After the merge it is one buyer with all the orders.' },
        { k: 'keep', label: 'Which one stays', kind: 'cards', val: keepDef, cols: 2, span: 2, opts: [['a', a.c.name, what(a)], ['b', b.c.name, what(b)]] },
        { k: 'moved', label: 'What moves over to the one that stays', kind: 'multi', val: D.MERGE_MOVES.map(function (x) { return x[0]; }), span: 2, opts: D.MERGE_MOVES, help: 'Orders keep their numbers and dates. What you leave out is deleted with the other account.' },
        { k: 'email', label: 'Email that is kept', kind: 'seg', val: 'stay', cols: 2, span: 2, opts: [['stay', stay.c.email, 'Of the one that stays'], ['go', go.c.email, 'Of the other one']] },
        { k: 'name', label: 'Name that is kept', kind: 'seg', val: 'stay', cols: 2, span: 2, opts: [['stay', stay.c.name, 'Of the one that stays'], ['go', go.c.name, 'Of the other one']] },
        { k: 'tell', kind: 'info', span: 2, label: 'Both addresses get an email by the CMS mailer, and the merge is written to Activity of the CMS.' }]),
      done: function (v) { var now = H.now(); var bb = ask ? (others.filter(function (r) { return r.id === v.other; })[0] || b) : b; var st = v.keep === 'b' ? bb : a; var g = v.keep === 'b' ? a : bb; var mv = v.moved || []; var at = Date.now();
        var cu = Object.assign({}, now.cust || {}); var sx = Object.assign({}, cu[st.id] || {}); var name = v.name === 'go' ? g.c.name : st.c.name; var email = v.email === 'go' ? g.c.email : st.c.email;
        if (mv.indexOf('notes') >= 0) { var tags = st.tags.slice(); g.tags.forEach(function (t) { if (tags.indexOf(t) < 0) { tags.push(t); } }); if (tags.length) { sx.tags = tags; } var note = [st.note, g.note].filter(function (x) { return x; }).join(' ').slice(0, 300); if (note) { sx.note = note; } }
        if (v.email === 'go' && g.mail !== st.mail) { sx.mail = g.mail; }
        cu[g.id] = Object.assign({}, cu[g.id] || {}, { merged: st.id, mergedHow: { moved: mv, name: name === st.c.name ? '' : name, email: email === st.c.email ? '' : email, at: at } }); cu[st.id] = sx; var p = { cust: cu };
        var bal = D.creditOf(now, g.id);
        if (mv.indexOf('credit') >= 0 && bal) { var cr = now.credit || {}; var lg = now.cCredit || {}; p.credit = {}; p.credit[st.id] = (cr[st.id] || 0) + bal; p.credit[g.id] = (cr[g.id] || 0) - bal;
          p.cCredit = {}; p.cCredit[st.id] = (lg[st.id] || []).concat([{ n: bal, src: 'merge', why: 'Came over from ' + g.c.email + '.', at: at }]); p.cCredit[g.id] = (lg[g.id] || []).concat([{ n: -bal, src: 'merge', why: 'Moved to ' + email + '.', at: at }]); }
        if (after) { after(st, g); }
        H.put(p); H.toast(g.c.email + ' is merged into ' + name + (mv.indexOf('orders') >= 0 && g.n ? ', with ' + D.many(g.n, 'order') : '') + '. Both got an email.', { tone: 'ok', href: 'Customer.dc.html', linkText: 'Open', go: H.go({ customer: st.id }) }); } }; };

  // What the catalogue boards got after the comparison with other shop platforms: an answer for a sold out product, products shown with a product,
  // a set of other products, a state for each language and more than one place for the stock.
  // Kept on the product itself, written with D.prodPatch like every other field of a product:
  //   bSold {how: 'stop' | 'pre' | 'tell', by: 'YYYY-MM-DD', cap: n}   when it is sold out ('pre' also sets oversell, which the stock boards read)
  //   bRel {how: 'auto' | 'hand', ids: [productId]}                   what the site shows with it
  //   bSet {on, parts: [[sku, units]], price: 'own' | 'sum', off: %}   a set of other products
  //   bLang {language index: 'live' | 'draft'}                         the state of each language after the main one
  // Shared store keys of this lane: bPlaces {storeId: [[id, name, note] for a place that was added, [id] for a sample place that was removed]} and bAt {sku: {placeId: units in that place}}.
  var bHash = function (s) { var h = 7; for (var i = 0; i < s.length; i++) { h = (h * 31 + s.charCodeAt(i)) % 9973; } return h; };
  // A day as a date field holds it, some days after the shared start, and the same day as a person reads it.
  D.bSoon = function (days) { var d = new Date(T0 + days * 86400000); return d.getFullYear() + '-' + p2(d.getMonth() + 1) + '-' + p2(d.getDate()); };
  D.bDay = function (iso) { var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(iso || '')); if (!m) { return ''; } return MON[Number(m[2]) - 1] + ' ' + Number(m[3]) + (Number(m[1]) === new Date(T0).getFullYear() ? '' : ', ' + m[1]); };

  // ----- When a product is sold out: stop selling (the default), keep selling as a pre-order, or let buyers leave their email.
  // The sample products with a sold out variant ask for the email. The buyers who wait are counted by D.waiters, the same count the phone board shows.
  D.bSOLD = { dripper: 'tell', seconds: 'tell', natsume: 'tell', finjan: 'tell' };
  D.bSold = function (p) { var b = p.bSold || {}; var how = p.oversell ? 'pre' : (b.how && b.how !== 'pre' ? b.how : (p.bSold ? 'stop' : (D.bSOLD[p.id] || 'stop'))); return { how: how, by: b.by || D.bSoon(14), cap: Math.max(0, Math.floor(Number(b.cap) || 0)) }; };
  // Buyers who left their email for a variant. The CMS mailer writes to them when stock arrives, so nobody waits for a variant that can be bought.
  D.bWaitOf = function (p, v, sim) { return p.status === 'live' && D.bSold(p).how === 'tell' ? D.waiters(v.sku, sim.stockOf(v.sku).avail) : 0; };
  D.bWaitAll = function (p, sim) { return p.variants.reduce(function (a, v) { return a + D.bWaitOf(p, v, sim); }, 0); };
  D.bWaitText = function (n) { return D.many(n, 'buyer waits', 'buyers wait'); };
  D.bSoldShort = function (p) { var b = D.bSold(p); return b.how === 'pre' ? 'Pre-order, ships by ' + D.bDay(b.by) : (b.how === 'tell' ? 'Stops selling, buyers leave their email' : 'Stops selling'); };
  D.bSoldText = function (p, sim) { var b = D.bSold(p); var w = D.bWaitAll(p, sim);
    return b.how === 'pre' ? 'Sold as a pre-order when sold out: ships by ' + D.bDay(b.by) + (b.cap ? ', ' + D.many(b.cap, 'pre-order') + ' at most.' : '.') : (b.how === 'tell' ? 'When sold out, buyers leave their email' + (w ? ': ' + D.bWaitText(w) + '.' : '.') : 'Stops selling when sold out.'); };

  // ----- Shown with a product: chosen by the shop (bought together first, then the same collection, then the best sellers) or picked by hand, 8 at most.
  D.bRelated = function (p, S, sim, n) {
    var b = p.bRel || {}; var all = D.prodsNow(S).filter(function (x) { return x.store === p.store && x.id !== p.id; });
    if (b.how === 'hand') { return (b.ids || []).map(function (id) { return all.filter(function (x) { return x.id === id; })[0]; }).filter(Boolean).slice(0, 8).map(function (x) { return { p: x, hand: true, why: x.status === 'live' ? 'Picked by hand' : 'Picked by hand, not on the site now' }; }); }
    var cols = D.colsOf(p.id, D.colsNow({ ids: [p.store], stockOf: sim.stockOf, S: S }, S)); var rows = (sim.per[p.store] || { rows: [] }).rows;
    return all.filter(function (x) { return x.status === 'live'; }).map(function (x) {
      var tog = rows.filter(function (o) { return o.lines.some(function (l) { return l.prod === p.id; }) && o.lines.some(function (l) { return l.prod === x.id; }); }).length;
      var col = cols.filter(function (c) { return c.prods.some(function (y) { return y.id === x.id; }); })[0];
      return { p: x, hand: false, tog: tog, col: col ? 1 : 0, why: tog ? 'Bought together ' + (tog === 1 ? 'once' : tog + ' times') : (col ? 'Also in ' + col.name : 'A best seller of the store') }; })
      .sort(function (x, y) { return y.tog - x.tog || y.col - x.col || (y.p.sold || 0) - (x.p.sold || 0); }).slice(0, n || 4);
  };

  // ----- A set of other products. Its stock is what the parts allow, its price is its own or the sum of the parts minus a percent.
  D.bSet = function (p) { var b = p && p.bSet; return b && b.on && (b.parts || []).length ? b : null; };
  D.bSetParts = function (b, S) { return ((b && b.parts) || []).map(function (it) { var x = D.variant(it[0], S); return x ? { sku: it[0], qty: Math.max(1, Math.floor(Number(it[1]) || 1)), p: x.p, v: x.v, name: x.p.name + (x.p.variants.length > 1 ? ', ' + x.v.label : '') } : null; }).filter(Boolean); };
  // The open batch that brings units of a product, or null. A product with units on their way cannot become a set: the batch would add units a set cannot hold.
  D.bSetBatch = function (p, S) { if (!p) { return null; } var skus = p.variants.map(function (v) { return v.sku; }); return D.batchesNow({ ids: [p.store] }, S).filter(function (b) { return b.lines.some(function (l) { return skus.indexOf(l.sku) >= 0; }); })[0] || null; };
  D.bSetBatchText = function (b) { return 'Receive or remove its batch first: ' + b.name + '.'; };
  D.bSetLeft = function (b, sim, S) { var ps = D.bSetParts(b, S); if (!ps.length || ps.length < (b.parts || []).length) { return 0; } return ps.reduce(function (a, x) { return Math.min(a, Math.floor(sim.stockOf(x.sku).avail / x.qty)); }, D.MAXQ); };
  // The part that holds the set back: the one that allows the fewest sets.
  D.bSetTight = function (b, sim, S) { var ps = D.bSetParts(b, S); var hit = null; var low = D.MAXQ + 1; ps.forEach(function (x) { var n = Math.floor(sim.stockOf(x.sku).avail / x.qty); if (n < low) { low = n; hit = x; } }); return hit; };
  D.bSetSum = function (b, S) { return D.bSetParts(b, S).reduce(function (a, x) { return a + (Number(x.v.price) || 0) * x.qty; }, 0); };
  D.bSetOff = function (b) { return Math.min(90, Math.max(0, Number(b && b.off) || 0)); };
  D.bSetPrice = function (b, S, cur) { return rc(D.bSetSum(b, S) * (1 - D.bSetOff(b) / 100), cur); };
  D.bSetText = function (b, S) { return D.bSetParts(b, S).map(function (x) { return x.qty + ' × ' + x.name; }).join(', '); };
  // After a price of a part changed: the patch that gives every set priced by its parts its new price, or null when nothing moves.
  D.bSetSync = function (S) {
    var o = {}; D.prodsNow(S).forEach(function (p) { var b = D.bSet(p); if (!b || b.price !== 'sum' || !p.variants.length) { return; } var pr = D.bSetPrice(b, S, D.store(p.store).cur);
      if (pr > 0 && Number(p.variants[0].price) !== pr) { o[p.id] = p.variants.map(function (v, i) { return i ? v : Object.assign({}, v, { price: pr }); }); } });
    var ids = Object.keys(o); if (!ids.length) { return null; } var patch = D.prodPatch(S, ids, {}); ids.forEach(function (id) { patch.prod[id].variants = o[id]; }); return patch;
  };
  // A row of D.prodRow for a set: what it can sell is what its parts allow.
  D.bRowFix = function (r, sim, S) {
    var b = D.bSet(r.p); if (!b) { return r; } var left = D.bSetLeft(b, sim, S); var at = r.p.variants.length ? sim.stockOf(r.p.variants[0].sku).lowAt : 5; var st = left === 0 ? 'out' : (left <= at ? 'low' : 'ok');
    r.isSet = true; r.left = left; r.nOut = st === 'out' ? r.nVar : 0; r.nLow = st === 'low' ? r.nVar : 0; r.stockText = D.n(left) + ' to sell'; r.setTip = 'A set of ' + D.bSetText(b, S) + '. An order takes the parts off the shelf.';
    if (!r.offSite && r.statusKey !== 'draft') { r.stockNote = st === 'out' ? 'a part is sold out' : (st === 'low' ? 'its parts run low' : 'what its parts allow'); r.stockFg = r.statusKey !== 'live' ? '#6f6d68' : { ok: '#177a53', low: '#8a5a00', out: '#a23a52' }[st]; }
    r.segs = [{ bg: st === 'out' ? '#e8b3bf' : (st === 'low' ? A : G), tip: 'What the parts allow: ' + left }]; return r;
  };
  // A row of D.stockRow for a set: nothing of its own is on a shelf, so it has no units, no value and no batch.
  D.bStockFix = function (r, sim, S) {
    var b = D.bSet(r.p); if (!b) { return r; } var left = D.bSetLeft(b, sim, S);
    return Object.assign({}, r, { isSet: true, avail: left, onHand: 0, value: 0, incoming: 0, state: left === 0 ? 'out' : (left <= r.lowAt ? 'low' : 'ok'), cover: r.units30 > 0 ? Math.floor(left / (r.units30 / 30)) : -1 });
  };

  // ----- A state for each language of the store. The first language is the main one: it follows the status of the product and every other language falls back to it.
  D.bLANG = { live: ['ok', 'Live'], draft: ['warn', 'Draft'], none: ['mute', 'Not translated yet'] };
  D.bLangState = function (t, i, own) {
    var has = function (k) { return !!String((t || {})[k] || '').trim(); }; if (i === 0) { return 'main'; }
    if (!has('name') && !has('tag') && !has('desc')) { return 'none'; } var o = (own || {})[i];
    return o === 'draft' || !has('name') ? 'draft' : (o === 'live' ? 'live' : (has('desc') ? 'live' : 'draft'));
  };
  D.bLangs = function (p) { var s = D.store(p.store); var tx = D.texts(p); return s.langs.map(function (l, i) { var st = D.bLangState(tx[i], i, p.bLang); return { lang: l, i: i, state: st, main: i === 0, canLive: !!String(tx[i].name || '').trim() }; }); };

  // ----- Places for the stock of a store. The shop is built in; a storeroom is the plain second place. Units that are not in another place are in the shop,
  // and an order takes from the shop first. A place holds what was moved to it (bAt), or its sample share.
  D.bPLACES = { kiln: [['kiln:back', 'Storeroom', 'Boxes from the kiln, not on the shelf yet']], matcha: [], dar: [['dar:back', 'Storeroom', 'Sealed bags, next to the roaster']] };
  D.bPlacesOf = function (sid, S) { var own = ((S && S.bPlaces) || {})[sid] || []; var gone = own.filter(function (x) { return x.length < 2; }).map(function (x) { return x[0]; });
    var more = (D.bPLACES[sid] || []).filter(function (x) { return gone.indexOf(x[0]) < 0; }).concat(own.filter(function (x) { return x.length > 1; })); return [{ id: sid + ':shop', name: 'Shop', note: 'Parcels are packed from here', main: true, store: sid }].concat(more.map(function (x) { return { id: x[0], name: x[1], note: x[2] || '', main: false, store: sid }; })); };
  // Where the units of one stock row are: {placeId: units}.
  D.bAtOf = function (r, S) {
    var places = D.bPlacesOf(r.store, S); var set = ((S && S.bAt) || {})[r.sku] || {}; var rest = r.isSet ? 0 : r.onHand; var out = {};
    places.slice(1).forEach(function (pl) { var seed = (D.bPLACES[r.store] || []).some(function (x) { return x[0] === pl.id; }) ? Math.floor((Number(r.v.stock) || 0) * [0.4, 0, 0.5, 0.3, 0][bHash(r.sku) % 5]) : 0;
      var n = Math.max(0, Math.min(rest, set[pl.id] === undefined ? seed : set[pl.id])); out[pl.id] = n; rest -= n; });
    out[places[0].id] = rest; return out;
  };
  // The places of the stores in view with what each holds, from the stock rows of the board.
  D.bPlaceRows = function (list, sim, S) {
    var out = []; sim.ids.forEach(function (sid) { var rs = list.filter(function (r) { return r.store === sid; }); var at = rs.map(function (r) { return D.bAtOf(r, S); });
      D.bPlacesOf(sid, S).forEach(function (pl) { var units = 0; var vars = []; rs.forEach(function (r, i) { var n = at[i][pl.id] || 0; units += n; if (n > 0) { vars.push({ r: r, n: n }); } });
        out.push(Object.assign({}, pl, { units: units, vars: vars.sort(function (a, b) { return b.n - a.n; }) })); }); });
    return out;
  };
  // Moving units of one variant from a place to another: the patch for bAt. Only the places after the shop are written; the shop holds the rest.
  D.bMovePatch = function (r, from, to, n, S) {
    var at = D.bAtOf(r, S); var main = D.bPlacesOf(r.store, S)[0].id; var set = Object.assign({}, ((S && S.bAt) || {})[r.sku] || {});
    if (from !== main) { set[from] = (at[from] || 0) - n; } if (to !== main) { set[to] = (at[to] || 0) + n; } var o = {}; o[r.sku] = set; return { bAt: o };
  };
  // A move with its line in the stock log (S.moves, the log every other change of stock writes). Its Undo puts the units back and takes out its own line only.
  D.bMoveDo = function (H, r, from, to, n, text) {
    var was = H.now(); var id = 'mv' + Date.now().toString(36) + Math.floor(Math.random() * 1e4);
    var line = { id: id, sku: r.sku, d: 0, why: 'Moved', note: 'Moved ' + n + ' from ' + from.name + ' to ' + to.name, born: H.T, who: H.sim.master ? 'master@example.com' : 'ana@kilnandco.example' };
    H.put(D.bMovePatch(r, from.id, to.id, n, was)); H.swap({ moves: [line].concat(H.now().moves || []).slice(0, 60) }); var back = H.back(was, ['bAt']);
    H.toast(text, { tone: 'ok', undo: function () { back(); H.swap({ moves: (H.now().moves || []).filter(function (x) { return x.id !== id; }) }); } });
  };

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

  // Set-up boards, what was added later: pickup places and local delivery (Shipping, Zone), product feeds, visits and tags, search and filters,
  // policy pages (Storefront), record types (Custom fields), a shop that comes over from another platform (Stores), privacy requests (Settings), five more emails (Emails).
  // The boards Shipping, Zone, Tax, Kit, Settings, Fields, Stores and Emails read this file.
  // Shared store:
  //   cfg {store: {pickup, taxId, riskHold}}       the three switches other boards read (pickup and riskHold are on unless set to false, taxId is off unless set)
  //   cfg {store: {dLocalOn, dLocal: {by, zips, far, price, min, eta}}}   local delivery: the switch and its rule
  //   cfg {store: {'dFeed:<id>': bool, dSearch: {looks, filters, syn}, 'dPol:<id>': 'none' | 'draft' | 'live', dNoTax: bool}}
  //   dPlaces {store: [[id, name, address, hours, ready]]}   pickup places made on Shipping
  //   dPlace {'store:id': {name, addr, hours, ready, gone}}   a change to one pickup place
  //   dTypes {store: [[id, name, fields, on, records, picks, made]]}   record types made on Custom fields
  //   dType {'store:id': {name, fields, on, gone}}   a change to one record type
  //   dRecs {'store:id': [[name, [values]]]}   records added to a type
  //   dMoves [{id, to, how, src, what, at}]   shops that are being brought over, started on Stores

  // ---- Pickup at the shop. The switch is cfg[store].pickup. A place: id, name, address, hours, ready in (a key of D.DS_READY). Pickup is always free.
  D.DS_READY = [['1h', '1 hour'], ['2h', '2 hours'], ['4h', '4 hours'], ['day', 'the next working day']];
  D.dsReady = function (id) { return (D.DS_READY.filter(function (x) { return x[0] === id; })[0] || D.DS_READY[1])[1]; };
  D.DS_PLACES = { kiln: [['p1', 'The studio', '1420 SE Alder Street, Portland, OR 97214', 'Monday to Saturday, 10:00 to 18:00', '2h']],
    matcha: [['p1', 'Teramachi shop', '京都市中京区 寺町通 二条下ル', 'Every day, 11:00 to 19:00', '4h']],
    dar: [['p1', 'The roastery', 'Al Quoz Industrial Area 3, Dubai', 'Saturday to Thursday, 9:00 to 21:00', '1h'], ['p2', 'Kiosk at the arts district', 'Warehouse 46, Al Quoz 1, Dubai', 'Every day, 10:00 to 22:00', 'day']] };
  D.dsPickOn = function (S, sid) { return D.cfg(S, sid, 'pickup', true) !== false; };
  D.dsPlaces = function (S, sid) { S = S || {}; var ch = S.dPlace || {};
    return (D.DS_PLACES[sid] || []).concat((S.dPlaces || {})[sid] || []).map(function (p) { var c = ch[sid + ':' + p[0]] || {}; var ready = c.ready || p[4];
      return { id: p[0], name: c.name || p[1], addr: c.addr || p[2], hours: c.hours || p[3], ready: ready, readyT: D.dsReady(ready), gone: !!c.gone, made: !!p[5] }; }).filter(function (p) { return !p.gone; }); };

  // ---- Local delivery: the store brings the order itself, near the shop. By a list of postcodes or by distance, with a price and a smallest order.
  D.DS_LOCAL = { kiln: { on: false, by: 'zip', zips: '97202, 97206, 97214, 97215, 97232', far: 5, price: 6, min: 30, eta: 'same' },
    matcha: { on: true, by: 'zip', zips: '604-0931, 604-0932, 604-8005, 604-8006', far: 4, price: 500, min: 3000, eta: 'same' }, dar: { on: true, by: 'far', zips: '', far: 25, price: 15, min: 80, eta: 'next' } };
  D.DS_LOCAL_ETA = [['same', 'The same day, for an order before 14:00'], ['next', 'The next working day'], ['pick', 'On a day the buyer picks at the checkout']];
  D.dsZips = function (t) { var out = []; String(t || '').split(/[,\n]/).forEach(function (x) { x = x.trim().toUpperCase(); if (x && out.indexOf(x) < 0) { out.push(x); } }); return out; };
  D.dsLocal = function (S, sid) { var b = D.DS_LOCAL[sid]; var o = Object.assign({}, b, D.cfg(S, sid, 'dLocal', {})); o.on = !!D.cfg(S, sid, 'dLocalOn', b.on); o.zipList = D.dsZips(o.zips);
    var miles = D.wt(S, sid, 0, 'unit') === 'oz'; o.unit = miles ? 'miles' : 'km'; o.farT = miles ? D.many(o.far, 'mile') : o.far + ' km';
    o.where = o.by === 'zip' ? D.many(o.zipList.length, 'postcode') : 'Up to ' + o.farT + ' from the shop'; o.etaT = (D.DS_LOCAL_ETA.filter(function (x) { return x[0] === o.eta; })[0] || D.DS_LOCAL_ETA[0])[1]; return o; };

  // ---- Product feeds: other sites read the catalogue from a feed. A format: id, name, who reads it, plugin id ('' is part of Commerce), plugin name, icon, what a product needs to be in it.
  D.DS_FEEDS = [['plain', 'Plain feed link', 'Any site or tool that reads a list of products', '', '', 'link', ['photo', 'price']], ['search', 'Shopping search', 'The shopping results of a search engine', 'feedsearch', 'Shopping search feed', 'search', ['photo', 'price', 'barcode']],
    ['social', 'Social shop', 'A shop tab and product tags on a social network', 'feedsocial', 'Social shop feed', 'users', ['photo', 'price']], ['compare', 'Price comparison', 'Sites that compare prices, with price and stock', 'feedcompare', 'Price comparison feed', 'tag', ['price', 'barcode']]];
  D.DS_LACK = { photo: 'no photo', price: 'no price', barcode: 'no barcode' };
  // The products that lack a photo or a barcode, by store. A product lacks a price when none of its variants has one.
  D.DS_NO_PHOTO = { kiln: ['seconds'], matcha: [], dar: ['qahwa'] };
  D.DS_NO_CODE = { kiln: ['seconds', 'vase'], matcha: ['chawan', 'starter'], dar: ['dallah'] };
  D.DS_FEED_BUILT = { kiln: 14, matcha: 41, dar: 6 };
  D.dsLacks = function (sid, p) { var out = []; if ((D.DS_NO_PHOTO[sid] || []).indexOf(p.id) >= 0) { out.push('photo'); } if (!p.variants.some(function (x) { return x.price > 0; })) { out.push('price'); } if ((D.DS_NO_CODE[sid] || []).indexOf(p.id) >= 0) { out.push('barcode'); } return out; };
  // The feeds of a store: the plain link, and each format of a plugin that is on there. n products are in it; out lists the ones left out, with why.
  D.dsFeeds = function (S, sid) { var prods = D.prodsNow(S).filter(function (p) { return p.store === sid && p.status === 'live'; });
    return D.DS_FEEDS.filter(function (f) { return !f[3] || D.plugOn(S, sid, f[3]); }).map(function (f) { var out = []; var why = {};
      prods.forEach(function (p) { var l = D.dsLacks(sid, p).filter(function (x) { return f[6].indexOf(x) >= 0; }); if (l.length) { out.push({ id: p.id, name: p.name, why: l }); l.forEach(function (x) { why[x] = (why[x] || 0) + 1; }); } });
      return { id: f[0], name: f[1], who: f[2], plug: f[3], plugName: f[4], icon: f[5], needs: f[6], on: !!D.cfg(S, sid, 'dFeed:' + f[0], true), all: prods.length, n: prods.length - out.length, out: out, why: why, built: D.DS_FEED_BUILT[sid] || 20,
        noCode: prods.filter(function (p) { return f[6].indexOf('barcode') < 0 && D.dsLacks(sid, p).indexOf('barcode') >= 0 && !out.some(function (o) { return o.id === p.id; }); }).length }; }); };
  D.dsFeedsOff = function (S, sid) { return D.DS_FEEDS.filter(function (f) { return f[3] && !D.plugOn(S, sid, f[3]); }).map(function (f) { return f[1]; }); };

  // ---- Visits and tags. Commerce counts visits itself, with no cookie of another company. A tag of another company is a plugin: plugin id, what the tag is for.
  D.DS_TAGS = [['tagstats', 'Analytics tag', 'Sends page views and orders to an analytics company'], ['tagads', 'Advertising tag', 'Tells an advertising company which ad led to an order']];
  D.dsTags = function (S, sid) { return D.DS_TAGS.filter(function (t) { return D.plugOn(S, sid, t[0]); }).map(function (t) { var p = D.plug(t[0]); return { id: t[0], name: t[1], what: t[2], plugName: p ? p.name : t[1] }; }); };
  // Of 100 visitors of the last 30 days: agreed in the cookie notice of the CMS, said no. The rest did not answer.
  D.DS_CONSENT = { kiln: [61, 27], matcha: [74, 15], dar: [58, 30] };

  // ---- Search and filters of the shop.
  D.DS_LOOKS = [['name', 'Name'], ['text', 'Text of the product'], ['sku', 'SKU'], ['tags', 'Tags']];
  D.DS_SYN = { kiln: ['mug = cup = tumbler', 'plate = dish', 'vase = pot'], matcha: ['matcha = 抹茶 = green tea powder', 'whisk = chasen = 茶筅', 'bowl = chawan'], dar: ['coffee = قهوة = beans', 'cup = finjan = فنجان'] };
  D.dsSynParse = function (t) { var list = []; var bad = '';
    String(t || '').split('\n').forEach(function (line) { var w = []; line.split('=').forEach(function (x) { x = x.trim(); if (x && w.indexOf(x) < 0) { w.push(x); } }); if (!w.length) { return; }
      if (w.length < 2) { bad = bad || 'Each line needs at least two words with = between them, such as mug = cup.'; } else if (w.some(function (x) { return x.length > 30; })) { bad = bad || 'A word has at most 30 characters.'; } else { list.push(w.join(' = ')); } });
    if (!bad && list.length > 40) { bad = 'At most 40 lines.'; } return { list: list, bad: bad }; };
  D.dsSearch = function (S, sid) { var c = D.cfg(S, sid, 'dSearch', {}); var opts = [];
    D.prodsNow(S).filter(function (p) { return p.store === sid && p.status !== 'archived'; }).forEach(function (p) { (p.opts || []).forEach(function (o) { if (opts.indexOf(o) < 0) { opts.push(o); } }); });
    var fopts = [['price', 'Price'], ['stock', 'In stock']].concat(opts.map(function (o) { return ['opt:' + o, o]; })); var ok = function (id) { return fopts.some(function (x) { return x[0] === id; }); };
    var fields = D.cfieldsNow(S, sid).filter(function (f) { return (f.rec === 'product' || f.rec === 'variant') && f.shows.indexOf('filter') >= 0 && opts.indexOf(f.name) < 0; }).map(function (f) { return f.name; });
    return { looks: (c.looks || ['name', 'text', 'tags']).filter(function (id) { return D.DS_LOOKS.some(function (x) { return x[0] === id; }); }), filters: (c.filters || ['price', 'stock'].concat(opts.length ? ['opt:' + opts[0]] : [])).filter(ok), syn: c.syn || D.DS_SYN[sid] || [], lookOpts: D.DS_LOOKS, filterOpts: fopts, fields: fields }; };

  // ---- Policy pages: pages of the CMS. id, name, address, where the shop links it. The state of each one by store: none (missing), draft or live.
  D.DS_POLICY = [['refund', 'Refunds and returns', '/policies/refunds', ['Footer', 'Checkout', 'Emails']], ['privacy', 'Privacy', '/policies/privacy', ['Footer', 'Checkout']], ['terms', 'Terms of sale', '/policies/terms', ['Footer', 'Checkout']], ['delivery', 'Delivery', '/policies/delivery', ['Footer', 'Checkout']]];
  D.DS_POLICY_AT = { kiln: { refund: 'live', privacy: 'live', terms: 'draft', delivery: 'none' }, matcha: { refund: 'live', privacy: 'live', terms: 'live', delivery: 'draft' }, dar: { refund: 'none', privacy: 'live', terms: 'live', delivery: 'none' } };
  D.dsPolicies = function (S, sid) { return D.DS_POLICY.map(function (p) { var st = D.cfg(S, sid, 'dPol:' + p[0], (D.DS_POLICY_AT[sid] || {})[p[0]] || 'none');
    return { id: p[0], name: p[1], path: p[2], links: p[3], state: st, live: st === 'live', draft: st === 'draft', none: st !== 'live' && st !== 'draft' }; }); };

  // ---- Record types: reusable records of the shop's own kind. A product picks one through a field of the kind Record.
  // id, name, fields [[name, kind of D.FIELD_KINDS]], the records that pick it (ids of D.FIELD_RECS), records [[name, [a value for each field]]], picks {product id: index of the record}
  D.DS_TYPES = {
    kiln: [['size', 'Size chart', [['Piece', 'text'], ['Height in cm', 'number'], ['Width in cm', 'number'], ['Holds', 'text']], ['product'], [['Mugs and cups', ['Mug', '9', '8.5', '250 to 350 ml']], ['Bowls', ['Ramen bowl', '9.5', '19', '1.1 litre']], ['Plates and platters', ['Dinner plate', '2.5', '26', '']]], { mug: 0, cups: 0, bowl: 1, plates: 2, platter: 2 }],
      ['designer', 'Designer', [['Name', 'text'], ['Short story', 'text'], ['Portrait', 'file'], ['Site', 'link']], ['product', 'collection'], [['Nora Whitfield', ['Nora Whitfield', 'Throws every mug and bowl of the studio.', 'nora.jpg', 'https://kilnandco.example/nora']], ['Ana Morales', ['Ana Morales', 'Mixes the glazes and makes the vases.', 'ana.jpg', '']]], { mug: 0, bowl: 0, cups: 0, teapot: 0, vase: 1, dripper: 1 }],
      ['care', 'Care guide', [['Dishwasher', 'bool'], ['Microwave', 'bool'], ['Note', 'text']], ['product'], [['Glazed stoneware', ['Yes', 'Yes', 'No sudden change from cold to hot.']], ['Unglazed clay', ['No', 'No', 'Wash by hand and let it dry in the air.']]], { mug: 0, plates: 0, bowl: 0, cups: 0, platter: 0, teapot: 0, dripper: 0, vase: 1 }]],
    matcha: [['farm', 'Tea farm', [['Name', 'text'], ['Region', 'text'], ['Harvest', 'text'], ['Photo', 'file']], ['product'], [['Uji, Kyoto', ['Okuda farm', 'Uji, Kyoto', 'First flush, May', 'uji.jpg']], ['Yame, Fukuoka', ['Hoshino garden', 'Yame, Fukuoka', 'First flush, late April', 'yame.jpg']]], { matcha: 0, starter: 0, sencha: 1, hojicha: 1 }],
      ['brew', 'Brewing guide', [['Water', 'text'], ['Grams', 'number'], ['Seconds', 'number']], ['product', 'variant'], [['Usucha', ['70 ml at 80 °C', '2', '15']], ['Sencha', ['200 ml at 70 °C', '5', '60']], ['Hojicha', ['250 ml at 95 °C', '5', '30']]], { matcha: 0, starter: 0, sencha: 1, hojicha: 2 }]],
    dar: [['farm', 'Coffee farm', [['Country', 'text'], ['Region', 'text'], ['Altitude in m', 'number'], ['Process', 'text']], ['product'], [['Guji, Ethiopia', ['Ethiopia', 'Guji', '2100', 'Washed']], ['Haraz, Yemen', ['Yemen', 'Haraz', '2300', 'Natural']]], { guji: 0, haraz: 1 }],
      ['brew', 'Brew guide', [['Method', 'text'], ['Grind', 'text'], ['Coffee to water', 'text']], ['product'], [['Espresso', ['Espresso machine', 'Fine', '1 to 2']], ['Dallah', ['Dallah on the stove', 'Coarse', '1 to 12']], ['Pour over', ['Paper filter', 'Medium', '1 to 16']]], { guji: 2, haraz: 2, blend: 0, qahwa: 1 }]] };
  D.DS_TYPE_ON = ['product', 'variant', 'collection'];
  D.dsTypes = function (S, sid) { S = S || {}; var ch = S.dType || {}; var more = S.dRecs || {}; var mine = D.prodsNow(S).filter(function (p) { return p.store === sid; }); var prods = mine.filter(function (p) { return p.status !== 'archived'; });
    return (D.DS_TYPES[sid] || []).concat((S.dTypes || {})[sid] || []).map(function (t) { var c = ch[sid + ':' + t[0]] || {}; var name = c.name || t[1]; var picks = Object.assign({}, t[5] || {});
      mine.forEach(function (p) { var own = (p.dPick || {})[t[0]]; if (own === undefined) { return; } if (own === null || own < 0) { delete picks[p.id]; } else { picks[p.id] = own; } });
      var records = (t[4] || []).concat(more[sid + ':' + t[0]] || []).map(function (r) { return { name: r[0], vals: r[1] || [] }; });
      return { id: t[0], name: name, key: D.cfieldKey(t[1], 0), fields: (c.fields || t[2]).map(function (f) { return { name: f[0], kind: f[1], kindT: D.fieldKind(f[1])[1] }; }), on: (c.on || t[3]).filter(function (r) { return D.DS_TYPE_ON.indexOf(r) >= 0; }), records: records, picks: picks,
        picked: prods.filter(function (p) { return picks[p.id] !== undefined && records[picks[p.id]]; }).length, of: prods.length, gone: !!c.gone, made: !!t[6] }; }).filter(function (t) { return !t.gone; }); };
  // The record a product picks in a type ('' when it picks none).
  D.dsPick = function (t, productId) { var r = t.picks[productId] === undefined ? null : t.records[t.picks[productId]]; return r ? r.name : ''; };
  // The index of the record a product picks in a type (-1 when it picks none). The product editor saves its pick as p.dPick {type id: index, or -1 for none}.
  D.dsPickAt = function (t, productId) { var i = t.picks[productId]; return i === undefined || !t.records[i] ? -1 : i; };

  // ---- A shop that comes over from another shop platform, with the plugin Mishka Migration. What comes over: id, name, what it means, found in the sample dry run, of them waiting for a decision.
  D.DS_MOVE = [['products', 'Products', 'With variants, prices, stock and custom fields', 412, 3], ['photos', 'Photos', 'Copied into the media of the CMS', 1630, 0], ['buyers', 'Customers', 'Names, addresses and whether they said yes to email', 2890, 12],
    ['orders', 'Orders, as history', 'In the lists and the reports. Nothing is charged or sent again', 7412, 0], ['codes', 'Discount codes', 'The codes that are still good, with their rules', 18, 2], ['redirects', 'Redirects from the old addresses', 'Each old address leads to its new page', 468, 0]];
  D.DS_MOVE_HOW = [['file', 'An export file', 'The file the other shop platform gives you when you export the shop.'], ['api', 'Its API', 'Mishka Migration reads the old shop while it stays open. A read-only key is enough.'], ['sheets', 'Spreadsheets', 'One sheet for products, one for customers, one for orders. The plugin has a template for each.']];
  D.dsMoveHow = function (id) { return (D.DS_MOVE_HOW.filter(function (x) { return x[0] === id; })[0] || D.DS_MOVE_HOW[0])[1]; };

  // ---- Privacy requests of the last 30 days. Sent files: the sample past of a store, and each file sent on the board of a buyer. Erased people: only those erased on the board of a buyer.
  D.DS_PRIV = { kiln: 2, matcha: 1, dar: 0 };
  D.dsPrivacy = function (S, sid) { var pv = (S || {}).cPriv || {}; var sent = D.DS_PRIV[sid] || 0; var erased = 0;
    Object.keys(pv).forEach(function (id) { var c = D.cust(id); if (!c || c.store !== sid) { return; } if (pv[id].sent) { sent++; } if (pv[id].erased) { erased++; } }); return { sent: sent, erased: erased, all: sent + erased }; };
  // Buyers of a store that are marked "no tax" on their own board (the leaf cust[id].taxfree).
  D.dsNoTax = function (S, sid) { var cu = (S || {}).cust || {}; return Object.keys(cu).filter(function (id) { var c = D.cust(id); return c && c.store === sid && cu[id].taxfree && !cu[id].merged; }).length; };

  // ---- Emails of the newer features, in the shape of D.MAILS. They start to count with the first one that is sent, so they add nothing to the emails of the last 30 days.
  D.DS_MAILS = [['pickready', 'Ready for pickup', 'When a pickup order is packed, with the address', 0, 0, true, 'store', 'Other moments, counted from the first one sent'], ['backstock', 'It is back in stock', 'To buyers who pressed "Tell me" on a sold out product', 0, 0, true, 'box', 'Other moments, counted from the first one sent'],
    ['paylink', 'Pay for the change to your order', 'When a changed order costs more, with a payment link', 0, 0, true, 'card', 'Other moments, counted from the first one sent'], ['mydata', 'Your data file', 'When a buyer asks for a copy of their data', 0, 0, true, 'shield', 'Other moments, counted from the first one sent'],
    ['credit', 'Store credit was added', 'When credit is added to the balance of a buyer', 0, 0, true, 'coin', 'Other moments, counted from the first one sent']];
  D.dsMails = function (S, sid) { return D.DS_MAILS.filter(function (x) { return x[0] !== 'pickready' || D.dsPickOn(S, sid); }); };
  D.DS_MAILTXT = { pickready: { en: ['Your order is ready for pickup', 'It is packed and waits for you at the shop. The address and the hours are below.'], es: ['Tu pedido está listo para recoger', 'Está preparado y te espera en la tienda. La dirección y el horario están abajo.'], ja: ['ご注文の準備ができました', '商品をご用意して店舗でお待ちしています。住所と営業時間は下記をご覧ください。'], ar: ['طلبك جاهز للاستلام', 'جهزنا طلبك وهو بانتظارك في المتجر. العنوان وساعات العمل في الأسفل.'] },
    backstock: { en: ['It is back in stock', 'You asked us to tell you. It is on the shelf again, and it may go fast.'], es: ['Vuelve a estar disponible', 'Nos pediste que te avisáramos. Ya está de nuevo en la tienda y puede agotarse pronto.'], ja: ['再入荷のお知らせ', 'ご希望の商品が再入荷しました。数に限りがありますので、お早めにどうぞ。'], ar: ['عاد المنتج إلى المخزون', 'طلبت منا أن نخبرك. المنتج متوفر من جديد وقد ينفد سريعا.'] },
    paylink: { en: ['Your order was changed', 'The change costs a little more. Pay the difference with the link below and we pack it right away.'], es: ['Hemos cambiado tu pedido', 'El cambio cuesta un poco más. Paga la diferencia con el enlace de abajo y lo preparamos enseguida.'], ja: ['ご注文内容を変更しました', '変更により差額が発生しました。下のリンクからお支払いいただくと、すぐに準備します。'], ar: ['تم تعديل طلبك', 'التعديل يكلف مبلغا إضافيا. ادفع الفرق من الرابط أدناه وسنجهز الطلب فورا.'] },
    mydata: { en: ['Your data file', 'Here is everything we keep about you: your details, addresses and orders. The link works for 7 days.'], es: ['Tu archivo de datos', 'Aquí tienes todo lo que guardamos sobre ti: tus datos, direcciones y pedidos. El enlace funciona durante 7 días.'], ja: ['お客様データのファイル', '当店が保管しているお客様の情報です。ご登録内容、住所、注文履歴が入っています。リンクの有効期間は7日間です。'], ar: ['ملف بياناتك', 'هذا كل ما نحتفظ به عنك: بياناتك وعناوينك وطلباتك. الرابط صالح لمدة 7 أيام.'] },
    credit: { en: ['You have store credit', 'We added credit to your balance. It is used first at your next checkout.'], es: ['Tienes saldo en la tienda', 'Hemos añadido saldo a tu cuenta. Se usa primero en tu próxima compra.'], ja: ['ストアクレジットを追加しました', '残高にクレジットを追加しました。次回のお会計で最初に使われます。'], ar: ['لديك رصيد في المتجر', 'أضفنا رصيدا إلى حسابك. يستخدم أولا عند الدفع في طلبك القادم.'] } };
  // The button of each of these emails, and the words of the buttons the older emails do not have.
  D.DS_MAILBTN = { pickready: 'place', backstock: 'product', paylink: 'pay', mydata: 'file', credit: 'shop' };
  D.DS_BTNTXT = { place: { en: 'See the pickup place', es: 'Ver el punto de recogida', ja: '受け取り場所を見る', ar: 'عرض مكان الاستلام' }, product: { en: 'See the product', es: 'Ver el producto', ja: '商品を見る', ar: 'عرض المنتج' }, file: { en: 'Download the file', es: 'Descargar el archivo', ja: 'ファイルをダウンロード', ar: 'تنزيل الملف' } };

  // Help from a model, the only way Commerce has it: a workflow or a task of the plugin Mishka Automation. Commerce has no AI of its own.
  // Each place names the workflows it can start and where the result lands: always a draft or a suggestion a person accepts, never a silent change.
  // The button shows only where the plugin is on (D.plugOn), so a store without it sees nothing of this.
  D.AUTO = {
    overview: ['the numbers of this store', [['week', 'Explain this week in plain words', 'What went up, what went down and the likely reason, from the same numbers as this page.', 'a note in the notification centre of the CMS'], ['today', 'What needs me today?', 'Reads Needs you, the stock and the carts and puts them in order.', 'a short list in the notification centre of the CMS'], ['ask', 'Answer a question about the numbers', 'Write the question below. It reads the reports, it does not guess.', 'an answer in the notification centre of the CMS']]],
    product: ['this product', [['text', 'Write the product text', 'From the name, the photos and the details already filled in.', 'a draft in the text field of the product editor'], ['seo', 'Write the search title and description', 'In the length a search page shows.', 'a draft in Search preview of the product editor'], ['lang', 'Translate into the other languages of the store', 'Every language the store has, in its own script.', 'drafts in each language, marked "not checked"'], ['tags', 'Suggest tags and a collection', 'From the text and from products like it.', 'suggestions on the product, you tick the ones to keep']]],
    order: ['this order', [['reply', 'Draft a reply to the buyer', 'In the language of the order, with its facts: what was paid, where the parcel is.', 'a draft in Email, you read it and send it'], ['sum', 'Sum up this order for a colleague', 'What happened, in five lines.', 'a staff note on the order']]],
    ret: ['this return', [['decide', 'Suggest a decision', 'Reads the words and the photos of the buyer against the return rules of the store.', 'a suggestion on the return, the decision stays yours'], ['reply', 'Draft the answer to the buyer', 'In the language of the order.', 'a draft in Email, you read it and send it']]],
    customer: ['this buyer', [['sum', 'Sum up this buyer', 'Orders, returns, what they buy and when.', 'a note on the customer'], ['reply', 'Draft an email to them', 'Write below what it is about.', 'a draft in Email, you read it and send it'], ['seg', 'Suggest segments they fit', 'From the segments the store has.', 'suggestions on the customer, you tick the ones to keep']]],
    segments: ['the buyers of this store', [['make', 'Describe the buyers in your own words', 'Such as "bought twice this year and nothing since June". It turns the words into rules.', 'a new segment as a draft, with its rules and its count to check'], ['find', 'Suggest segments worth having', 'Looks for groups that buy alike.', 'draft segments, none is used until you say so']]],
    discount: ['this discount', [['text', 'Write the words for the banner and the email', 'In every language of the store.', 'drafts in Emails and in the banner block'], ['who', 'Suggest who should get it', 'From the segments and what they bought.', 'a suggestion on the discount, you pick']]],
    emails: ['the emails of this store', [['voice', 'Write this email in the voice of the store', 'Reads the pages of the site for the tone.', 'a draft of the text, the sent email stays as it is until you save'], ['lang', 'Translate into the other languages', 'Every language the store has.', 'drafts in each language, marked "not checked"']]],
    cart: ['this cart', [['mail', 'Write the reminder for this cart', 'Names what is in the cart, in the language of the buyer.', 'a draft of the reminder, you send it']]],
    carts: ['the open carts', [['why', 'Say why carts are left', 'Groups the carts by where they stopped and what was in them.', 'a note in the notification centre of the CMS'], ['mail', 'Write a reminder for each group', 'One text for each reason.', 'drafts in Emails, nothing is sent']]],
    stock: ['the stock of this store', [['order', 'Suggest what to reorder', 'From the sales of the last weeks and the time a delivery takes.', 'a list of batches to expect, as suggestions in Stock that you accept one by one'], ['slow', 'Find what does not sell', 'Units that sit on the shelf and what they cost.', 'a note in the notification centre of the CMS']]],
    reports: ['the reports', [['ask', 'Answer a question about the numbers', 'Write the question below. It reads the reports, it does not guess.', 'a new report as a draft, with the rows it used'], ['week', 'Write the weekly summary', 'For the owner, in plain words.', 'a draft email to the people you name']]]
  };
  D.auto = function (H, o) {
    var S = H.S; var sim = H.sim; var def = D.AUTO[o.place] || D.AUTO.overview; var about = o.about || def[0];
    var ids = sim.all ? (o.store ? [o.store] : D.STORES.map(function (s) { return s.id; })) : [sim.site];
    var on = ids.some(function (id) { return D.plugOn(S, id, 'automation'); });
    var tasks = (o.only ? def[1].filter(function (t) { return o.only.indexOf(t[0]) >= 0; }) : def[1]);
    var fields = [{ k: 'task', label: 'What should it do', kind: 'cards', cols: 1, span: 2, val: tasks[0][0], opts: tasks.map(function (t) { return [t[0], t[1], t[2] + ' The result is ' + t[3] + '.']; }) },
      { k: 'note', label: 'Anything it should know', kind: 'area', len: 300, span: 2, ph: 'Optional. Such as the tone, a fact, or what to leave out.' },
      { k: 'about', kind: 'info', span: 2, label: 'A person always checks it first: the result waits as a draft and nothing changes until someone accepts it. This starts a workflow of the plugin Mishka Automation. The model, the cost limit and who may run it are set there, not in Commerce. The run is listed in Activity of the CMS, and the notification centre tells you when the draft is ready. Any plugin can add a workflow to this list.' }];
    H.forms.auto = { title: 'Ask Mishka Automation', sub: 'About ' + about + '.', icon: 'spark', w: 600, submit: 'Start the workflow', busy: 'Starting…', fields: fields,
      done: function (v) { var t = tasks.filter(function (x) { return x[0] === v.task; })[0] || tasks[0];
        H.toast('The workflow "' + t[1] + '" runs in Mishka Automation. The result will be ' + t[3] + '. Nothing is changed until you accept it.', { tone: 'ok', ms: 9000 }); } };
    return { on: on, go: H.form('auto', {}), tip: 'Added by the plugin Mishka Automation: a workflow does the work, the result waits as a draft' };
  };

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

  // Step 5: what a shop adds on top of the core. A plugin is a package of mishka_installer: it fills slots of the boards and listens to events.
  // What an admin changes here lives in the shared store: plug {'store:id': true or false}, plugAdd [ids taken from the library], plugVer {id: version after an update}.
  // lib: false is installed in the sample world, true waits in the library. needed: Commerce does not run without it. on: the stores it is on in by default.
  D.PLUGS = [
    { id: 'pay', name: 'Mishka Pay', by: 'Mishka', kind: 'official', ver: '1.4.2', next: '', needed: true, lib: false, price: 'Free', icon: 'card', tile: '#f2f1fc', ink: '#4f4bcc', on: ['kiln', 'matcha', 'dar'],
      what: 'Takes the money: providers, ways to pay, refunds, payouts and tax.',
      slots: ['commerce:payments:providers', 'commerce:provider:methods', 'commerce:provider:side', 'commerce:tax:services'], events: ['commerce:payment:before_charge', 'commerce:refund:before_send', 'commerce:tax:before_calculate'],
      adds: [['Providers', 'Stripe, PayPal, Cash on delivery and Bank transfer', 'Providers'], ['Page', 'Payments', 'Providers'], ['Page', 'Tax', 'Tax'], ['Page', 'Payouts', 'Payouts']], may: ['Read orders and carts', 'Write payments and refunds', 'Keep the keys of a provider, encrypted'] },
    { id: 'automation', name: 'Mishka Automation', by: 'Mishka', kind: 'official', ver: '0.9.0', next: '', needed: false, lib: false, price: 'Free', icon: 'flow', tile: '#eef1fb', ink: '#3d55b8', on: ['kiln', 'matcha', 'dar'],
      what: 'Workflows that start at a step of an order, a cart that was left or a rule of the store.',
      slots: ['commerce:carts:recovery', 'commerce:order:steps'], events: ['commerce:order:before_step', 'commerce:cart:left', 'commerce:stock:ran_low', 'commerce:rule:before_run'],
      adds: [['Workflows', 'One or more at every step of an order', 'Flow'], ['Reminders', 'The emails of a cart that was left', 'Carts'], ['Rules', 'The "then" of a custom rule', 'Rules']], may: ['Read orders, carts and buyers', 'Send through the channels of the CMS', 'Write notes on an order'] },
    { id: 'labels', name: 'Parcel labels', by: 'Mishka', kind: 'official', ver: '2.0.3', next: '2.1.0', needed: false, lib: false, price: 'Free', icon: 'truck', tile: '#fbf0e3', ink: '#8a5a00', on: ['kiln', 'matcha', 'dar'],
      what: 'Buys and prints the label of a courier, and follows the parcel to the door.',
      slots: ['commerce:fulfilment:carriers', 'commerce:shipping:carriers', 'commerce:order:timeline', 'commerce:shipment:actions'], events: ['commerce:order:before_step', 'commerce:shipping:rates', 'commerce:shipment:moved'],
      adds: [['Couriers', 'USPS, Yamato Transport, Aramex and DHL Express', 'Shipping'], ['Events', 'Label bought, picked up, at the door', 'Shipment']], may: ['Read orders and addresses', 'Write parcels and tracking', 'Call the courier of the store'],
      news: 'Return labels by QR code, and a faster tracking page.' },
    { id: 'warehouse', name: 'Warehouse', by: 'Mishka', kind: 'official', ver: '1.1.0', next: '', needed: false, lib: false, price: 'Free', icon: 'layers', tile: '#f2f1ec', ink: '#5c5a54', on: ['kiln'],
      what: 'Shelves, a pick list and one more step of the order: Picked.',
      slots: ['commerce:order:steps', 'commerce:stock:locations'], events: ['commerce:order:before_step', 'commerce:stock:before_move'],
      adds: [['Order step', 'Picked, between Paid and Packed', 'Flow'], ['Stock', 'A shelf for every variant', 'Stock'], ['Fulfilment', 'The lane "To pick" and the pick list', 'Fulfilment']], may: ['Read orders and stock', 'Write the step of an order', 'Write stock moves'] },
    { id: 'reviews', name: 'Product reviews', by: 'Northwind Studio', kind: 'community', ver: '3.2.1', next: '3.3.0', needed: false, lib: false, price: 'Free', icon: 'star', tile: '#fdf8ea', ink: '#8a5a00', on: ['kiln', 'matcha', 'dar'],
      what: 'Stars and reviews from buyers, asked for by email after delivery.',
      slots: ['commerce:product:main', 'commerce:products:columns', 'commerce:collections:rules', 'commerce:storefront:blocks'], events: ['commerce:order:before_step', 'commerce:product:before_show'],
      adds: [['Email', 'Ask for a review, 7 days after delivery', 'Emails'], ['Block', 'Stars and reviews, for the page builder', 'Kit'], ['Column', 'Stars in the list of products', 'Products']], may: ['Read orders and products', 'Write reviews', 'Send one email for each order'],
      news: 'Photos in a review, and a reply from the store.' },
    { id: 'gifts', name: 'Gift notes', by: 'Paper Crane', kind: 'community', ver: '1.0.4', next: '', needed: false, lib: false, price: 'Free', icon: 'gift', tile: '#fbeef1', ink: '#a23a52', on: ['kiln', 'dar'],
      what: 'A note from the buyer, printed on the slip with no prices.',
      slots: ['commerce:order:main', 'commerce:orders:columns', 'commerce:storefront:blocks'], events: ['commerce:order:before_place', 'commerce:order:before_print'],
      adds: [['Card', 'The note on the page of an order', 'Order'], ['Column', 'Note, in the list of orders', 'Orders'], ['Block', 'A gift box at the checkout', 'Kit'], ['Field', 'Gift note, on an order', 'Fields']], may: ['Read orders', 'Write one field of an order'] },
    { id: 'migration', name: 'Mishka Migration', by: 'Mishka', kind: 'official', ver: '0.4.0', next: '', needed: false, lib: false, price: 'Free', icon: 'swap', tile: '#e9f6ef', ink: '#177a53', on: ['kiln', 'matcha', 'dar'],
      what: 'Brings a WooCommerce shop over: products, variants, photos, buyers, orders and the old addresses.',
      slots: ['commerce:io:sources'], events: ['commerce:io:before_import'],
      adds: [['Import', 'WooCommerce as a source, on every page', 'Products']], may: ['Read a shop you connect', 'Write products, buyers and orders'] },
    { id: 'giftcards', name: 'Gift cards', by: 'Mishka', kind: 'official', ver: '1.0.0', next: '', needed: false, lib: true, price: 'Free', icon: 'receipt', tile: '#f2f1fc', ink: '#4f4bcc', on: [],
      what: 'Cards with a balance, sold as a product and spent as a way to pay.', slots: ['commerce:discounts:kinds', 'commerce:provider:methods', 'commerce:product_edit:kinds'], events: ['commerce:payment:before_charge'], adds: [['Product kind', 'Gift card', 'ProductEdit'], ['Way to pay', 'Gift card balance', 'Providers']], may: ['Read orders', 'Write payments'] },
    { id: 'digital', name: 'Digital goods', by: 'Mishka', kind: 'official', ver: '0.8.0', next: '', needed: false, lib: true, price: 'Free', icon: 'download', tile: '#eef1fb', ink: '#3d55b8', on: [],
      what: 'Files and licence keys, delivered by a link after the money arrives.', slots: ['commerce:product_edit:kinds', 'commerce:order:main'], events: ['commerce:order:before_step'], adds: [['Product kind', 'A file or a key', 'ProductEdit'], ['Email', 'Your download', 'Emails']], may: ['Read orders', 'Keep files in the storage of the CMS'] },
    { id: 'subs', name: 'Subscriptions', by: 'Mishka', kind: 'official', ver: '0.6.0', next: '', needed: false, lib: true, price: 'Free', icon: 'loop', tile: '#e9f6ef', ink: '#177a53', on: [],
      what: 'A product that renews: weekly coffee, a monthly box. Uses the plans and invoices of Mishka Pay.', slots: ['commerce:product_edit:kinds', 'commerce:customer:side', 'commerce:overview:cards'], events: ['commerce:payment:before_charge', 'commerce:order:before_step'], adds: [['Product kind', 'Subscription', 'ProductEdit'], ['Card', 'Money that comes every month', 'Main']], may: ['Read orders and buyers', 'Write orders on a schedule'] },
    { id: 'loyalty', name: 'Loyalty points', by: 'Northwind Studio', kind: 'community', ver: '2.4.0', next: '', needed: false, lib: true, price: 'Paid', icon: 'spark', tile: '#fdf8ea', ink: '#8a5a00', on: [],
      what: 'Points for every order, spent as a discount.', slots: ['commerce:customers:groups', 'commerce:customer:timeline', 'commerce:discounts:kinds', 'commerce:overview:cards'], events: ['commerce:order:before_step', 'commerce:cart:before_price'], adds: [['Discount kind', 'Points', 'Discounts'], ['Group', 'Members of the club', 'Customers']], may: ['Read orders and buyers', 'Change the price of a cart'] },
    { id: 'sms', name: 'SMS and chat notices', by: 'Relay Works', kind: 'community', ver: '1.3.2', next: '', needed: false, lib: true, price: 'Paid', icon: 'chat', tile: '#eef1fb', ink: '#3d55b8', on: [],
      what: 'The emails of the store, also as SMS or in a chat app.', slots: ['commerce:emails:channels'], events: ['commerce:email:before_send'], adds: [['Channel', 'SMS and chat, next to email', 'Emails']], may: ['Read the phone of a buyer', 'Send through your SMS account'] },
    { id: 'liverates', name: 'Live courier rates', by: 'Relay Works', kind: 'community', ver: '1.1.0', next: '', needed: false, lib: true, price: 'Paid', icon: 'route', tile: '#fbf0e3', ink: '#8a5a00', on: [],
      what: 'The price of the courier for this parcel, asked at the checkout.', slots: ['commerce:shipping:rates'], events: ['commerce:shipping:rates'], adds: [['Rate', 'Worked out by the courier', 'Shipping']], may: ['Read carts and addresses', 'Call the courier of the store'] },
    { id: 'books', name: 'Accounting export', by: 'Ledgerline', kind: 'community', ver: '2.0.0', next: '', needed: false, lib: true, price: 'Paid', icon: 'book', tile: '#f2f1ec', ink: '#5c5a54', on: [],
      what: 'Every payout, fee and refund posted to your books by itself.', slots: ['commerce:payouts:exports'], events: ['commerce:payout:paid', 'commerce:refund:before_send'], adds: [['Export', 'A line in the books for each payout', 'Payouts']], may: ['Read payouts, fees and refunds'] },
    { id: 'sap', name: 'SAP connector', by: 'Mishka', kind: 'enterprise', ver: '1.0.0', next: '', needed: false, lib: true, price: 'Enterprise', icon: 'server', tile: '#f2f1ec', ink: '#17161a', on: [],
      what: 'Products, stock, prices and orders in step with SAP, both ways.', slots: ['commerce:io:sources', 'commerce:stock:locations', 'commerce:order:steps'], events: ['commerce:io:before_import', 'commerce:io:before_export', 'commerce:order:before_step', 'commerce:stock:before_move'], adds: [['Import and export', 'SAP as a source and a target, on every page', 'Products'], ['Order step', 'Sent to SAP', 'Flow']], may: ['Read and write products, stock and orders', 'Call your SAP system'] },
    { id: 'dsd', name: 'Direct store delivery', by: 'Mishka', kind: 'enterprise', ver: '0.9.0', next: '', needed: false, lib: true, price: 'Enterprise', icon: 'pin', tile: '#f2f1ec', ink: '#17161a', on: [],
      what: 'Route sales: a driver delivers to shops, takes orders on the way and settles at the end of the day.', slots: ['commerce:order:steps', 'commerce:fulfilment:carriers', 'commerce:io:sources'], events: ['commerce:order:before_step', 'commerce:stock:before_move', 'commerce:io:before_export'], adds: [['Order steps', 'Loaded on the van, handed over', 'Flow'], ['Courier', 'Your own drivers and routes', 'Fulfilment']], may: ['Read and write orders and stock', 'Follow a driver on the route'] }];
  D.PLUG_KIND = { official: ['Made by Mishka', 'info'], community: ['Community', 'mute'], enterprise: ['Enterprise', 'dark'] };
  D.plug = function (id) { return D.PLUGS.filter(function (p) { return p.id === id; })[0] || null; };
  // Is this plugin on in this store, with the switches of the admin applied?
  D.plugOn = function (S, sid, id) { var p = D.plug(id); if (!p) { return false; } var here = (S && S.plugAdd) || []; if (p.lib && here.indexOf(id) < 0) { return false; } if ((S && S.plugGone || []).indexOf(id) >= 0) { return false; }
    var v = ((S && S.plug) || {})[sid + ':' + id]; return v === undefined ? p.on.indexOf(sid) >= 0 : !!v; };
  // Why a plugin cannot be switched off in a store right now ('' when it can). orders: the orders of that store. Every board that offers the switch asks here,
  // so a plugin never leaves while work that needs it is under way.
  D.plugBusy = function (S, sid, id, orders) { var p = D.plug(id); if (!p) { return ''; } if (p.needed) { return 'Commerce cannot take money without ' + p.name + '.'; } var L = D.lanes(orders || []);
    if (id === 'warehouse') { var w = L.pick.length; return w ? D.many(w, 'order') + (w === 1 ? ' waits' : ' wait') + ' for its pick list. Pick ' + (w === 1 ? 'it' : 'them') + ' first.' : ''; }
    if (id === 'labels') { var n = L.packed.length + L.way.length; return n ? D.many(n, 'parcel') + (n === 1 ? ' carries' : ' carry') + ' a label of this plugin. ' + (n === 1 ? 'It has' : 'They have') + ' to arrive first.' : ''; }
    if (id === 'automation') { var a = D.flowSum(S, sid).autos; var own = D.rulesNow(S, sid).filter(function (r) { return r.on; }).length; var rem = D.builtRules(S, sid).filter(function (r) { return r.group === 'Carts' && r.on; }).length;
      var uses = [a ? D.many(a, 'workflow') + ' of the order steps (Order flow)' : '', own ? D.many(own, 'rule') + ' of your own (Rules)' : '', rem ? D.many(rem, 'cart reminder') + ' (Abandoned carts)' : ''].filter(function (x) { return x; });
      return uses.length ? 'It runs ' + uses.join(uses.length > 2 ? ', ' : ' and ').replace(/, ([^,]*)$/, ' and $1') + '. Switch ' + (a + own + rem === 1 ? 'it' : 'them') + ' off first.' : ''; }
    return ''; };
  // Every plugin with its state: here (installed), stores (where it is on), ver (after an update), upd (an update waits).
  D.plugsNow = function (S) { var add = (S && S.plugAdd) || []; var gone = (S && S.plugGone) || []; var ver = (S && S.plugVer) || {};
    return D.PLUGS.map(function (p) { var here = (p.lib ? add.indexOf(p.id) >= 0 : true) && gone.indexOf(p.id) < 0; var stores = here ? D.STORES.filter(function (s) { return D.plugOn(S, s.id, p.id); }).map(function (s) { return s.id; }) : [];
      var sl = D.plugSlots(p); return Object.assign({}, p, { slots: sl, places: D.slotPlaces(sl), here: here, stores: stores, ver: ver[p.id] || p.ver, upd: here && !!p.next && !ver[p.id], kindText: D.PLUG_KIND[p.kind][0], kindTone: D.PLUG_KIND[p.kind][1] }); }); };
  // A slot is one name (an event of mishka_installer). The same slot can be drawn on several boards: each drawing is a place.
  // A plugin claims only the slots a board really draws (D.SLOTLIST, made by the build from the pages); a name no page draws is left out until a board draws it.
  D.plugSlots = function (p) { var L = D.SLOTLIST; return !L ? p.slots.slice() : p.slots.filter(function (n) { return L.some(function (x) { return x.n === n; }); }); };
  D.slotPlaces = function (names) { var L = D.SLOTLIST; return !L ? names.length : L.filter(function (x) { return names.indexOf(x.n) >= 0; }).length; };
  // One count for every board that names plugins. sid null counts the whole install (a master in All stores).
  D.plugSum = function (S, sid) { var all = D.plugsNow(S); var here = all.filter(function (p) { return p.here; }); var on = sid ? here.filter(function (p) { return p.stores.indexOf(sid) >= 0; }) : here.filter(function (p) { return p.stores.length; });
    var sl = D.slotSum(S, sid);
    return { installed: here.length, on: on.length, off: here.length - on.length, updates: here.filter(function (p) { return p.upd; }).length, library: all.length - here.length, slotsUsed: sl.full, slots: sl.all, names: on.map(function (p) { return p.name; }) }; };
  // The slots of the boards (D.SLOTLIST is made by the build from the pages) with the plugins that fill each one in this store.
  D.slotsNow = function (S, sid) { var on = D.plugsNow(S).filter(function (p) { return p.here && (sid ? p.stores.indexOf(sid) >= 0 : p.stores.length); });
    return (D.SLOTLIST || []).map(function (x) { return { n: x.n, f: x.f, what: x.what, by: on.filter(function (p) { return p.slots.indexOf(x.n) >= 0; }) }; }); };
  // The slots by name, each with the boards it is drawn on: {n, what, boards [file], by [plugins]}. Every count of slots reads this.
  D.slotNames = function (S, sid) { var out = []; var at = {}; D.slotsNow(S, sid).forEach(function (x) { var y = at[x.n]; if (!y) { y = at[x.n] = { n: x.n, what: x.what, boards: [], by: x.by }; out.push(y); } if (y.boards.indexOf(x.f) < 0) { y.boards.push(x.f); } if (!y.what && x.what) { y.what = x.what; } }); return out; };
  // One count of slots for every board: all (names), full (names a plugin that is on fills), empty, places (drawings on the boards) and placesFull.
  D.slotSum = function (S, sid) { var names = D.slotNames(S, sid); var full = names.filter(function (x) { return x.by.length; });
    return { all: names.length, full: full.length, empty: names.length - full.length, places: names.reduce(function (a, x) { return a + x.boards.length; }, 0), placesFull: full.reduce(function (a, x) { return a + x.boards.length; }, 0), boards: Object.keys(names.reduce(function (o, x) { x.boards.forEach(function (b) { o[b] = 1; }); return o; }, {})).length }; };
  // Server events of mishka_installer: a plugin listens and can change what Commerce does. name, when it runs, what a listener may do.
  D.EVENTS_IN = [['commerce:cart:before_price', 'A cart is priced', 'Change a price or add a line, such as points or a bundle price'], ['commerce:order:before_place', 'The buyer presses Pay', 'Stop the checkout with a reason, or add a field'], ['commerce:payment:before_charge', 'The money is asked for', 'Take the payment: a provider of Mishka Pay'],
    ['commerce:shipping:rates', 'The rates of a cart are listed', 'Add, change or hide a rate'], ['commerce:tax:before_calculate', 'Tax of a cart is worked out', 'Answer with the tax: the service of the provider'], ['commerce:order:before_step', 'An order reaches a step', 'Do work at the step, or hold the order until it is done'],
    ['commerce:refund:before_send', 'Money goes back', 'Send the refund through the provider'], ['commerce:order:before_print', 'A slip or an invoice is made', 'Add lines to the paper'], ['commerce:stock:before_move', 'Stock goes in or out', 'Follow it in another system'], ['commerce:stock:ran_low', 'A variant runs low', 'Tell someone, or order more'],
    ['commerce:cart:left', 'A cart is left for 30 minutes', 'Start a reminder'], ['commerce:shipment:moved', 'The courier reports', 'Write the event to the parcel'], ['commerce:product:before_show', 'A product page is built', 'Add a piece, such as stars'], ['commerce:email:before_send', 'An email is about to go', 'Send it on another channel too'],
    ['commerce:payout:paid', 'A payout reaches the bank', 'Post it to the books'], ['commerce:io:before_import', 'Records come in', 'Read another format or system'], ['commerce:io:before_export', 'Records go out', 'Write another format or system'], ['commerce:rule:before_run', 'A rule of the store holds', 'Do the "then" of the rule']];
  D.eventsNow = function (S, sid) { var on = D.plugsNow(S).filter(function (p) { return p.here && (sid ? p.stores.indexOf(sid) >= 0 : p.stores.length); });
    return D.EVENTS_IN.map(function (e) { return { n: e[0], when: e[1], may: e[2], by: on.filter(function (p) { return p.events.indexOf(e[0]) >= 0; }) }; }); };
  // What Commerce tells the outside: the events of a webhook, and the "when" of a custom rule. name, what happened, the record it carries.
  D.EVENTS_OUT = [['order.placed', 'An order is placed', 'order'], ['order.paid', 'The money arrived', 'order'], ['order.step_changed', 'An order reached a step', 'order'], ['order.shipped', 'The courier took the parcel', 'order'], ['order.delivered', 'The parcel is at the door', 'order'], ['order.cancelled', 'An order was cancelled', 'order'],
    ['refund.created', 'Money went back to a buyer', 'refund'], ['return.opened', 'A buyer asked to send something back', 'return'], ['product.created', 'A product was added', 'product'], ['product.updated', 'A product was changed', 'product'], ['stock.changed', 'Stock went in or out', 'variant'], ['stock.low', 'A variant runs low', 'variant'],
    ['cart.left', 'A cart was left for 30 minutes', 'cart'], ['cart.recovered', 'A cart that was left became an order', 'cart'], ['customer.created', 'A new buyer', 'customer'], ['discount.used', 'A code was used on an order', 'discount'], ['payout.paid', 'A payout reached the bank', 'payout']];

  // Order flow. The steps of an order are a list a store can change: its own steps, the step of a plugin, and the workflows each step starts.
  // Changes live in the shared store: flowName {'store:step': name}, flowAdd {store: [{id, k, after, who, hrs}]}, flowWho and flowHrs {'store:step': value}, flowOff {'store:step:i': true} for a workflow that is switched off.
  D.FLOW_WHO = { placed: 'The buyer', paid: 'The provider', picked: 'Warehouse team', packed: 'Packing team', shipped: 'The courier', delivered: 'The courier' };
  D.FLOW_HRS = { placed: 0, paid: 1, picked: 4, packed: 24, shipped: 24, delivered: 96 }; // the target: hours an order may wait before it reaches the step
  D.FLOW_TEAMS = ['The buyer', 'The provider', 'Warehouse team', 'Packing team', 'Support team', 'The courier', 'Nobody, it happens by itself'];
  // The steps of a store as they are now. orders: the orders of that store (sim.orders of one store), to count who waits where; leave it out for names only.
  // n is the number of orders that reached the step and wait for the next one. The lanes of Fulfilment are the same orders: lanes names the lane a step reads.
  D.flowNow = function (S, sid, orders) { S = S || {}; var nm = S.flowName || {}; var who = S.flowWho || {}; var hrs = S.flowHrs || {}; var off = S.flowOff || {};
    var f = D.flow(sid, S).filter(function (s) { return !s.plug || D.plugOn(S, sid, s.plug.toLowerCase()); }).map(function (s) { return Object.assign({}, s, { core: !s.plug, own: false }); });
    ((S.flowAdd || {})[sid] || []).forEach(function (a) { var at = f.map(function (s) { return s.id; }).indexOf(a.after); f.splice(at < 0 ? f.length - 1 : at + 1, 0, { id: a.id, k: a.k, icon: 'flag', by: 'this store', plug: '', auto: [], when: 'The step ' + a.k + ' is done', core: false, own: true, who0: a.who, hrs0: a.hrs }); });
    var L = orders ? D.lanes(orders, S) : null; var pick = f.some(function (s) { return s.id === 'picked'; });
    var count = { placed: orders ? orders.filter(function (o) { return o.pay === 'pending'; }).length : 0, paid: L ? (pick ? L.pick.length : L.pack.length) : 0, picked: L ? L.pack.length : 0, packed: L ? L.packed.length : 0, shipped: L ? L.way.length : 0, delivered: L ? L.done.length : 0 };
    var lane = { paid: pick ? 'pick' : 'pack', picked: 'pack', packed: 'packed', shipped: 'way', delivered: 'done' };
    return f.map(function (s, i) { var key = sid + ':' + s.id; var mine = ((S.flowWf || {})[sid] || []).filter(function (w) { return w.step === s.id; });
      var auto = (s.auto || []).map(function (a, j) { var b = D.FLOW_BUILT[a]; if (b) { var r = D.builtRules(S, sid).filter(function (x) { return x.id === b; })[0]; return { t: r.t, i: j, on: r.on, built: b, key: r.key }; } return { t: a, i: j, on: !off[key + ':' + j] }; })
        .concat(mine.map(function (w) { return { t: w.t, i: w.id, on: !off[key + ':' + w.id], made: true }; }));
      return Object.assign({}, s, { no: i + 1, k: nm[key] || s.k, k0: s.k, renamed: !!nm[key] && nm[key] !== s.k, who: who[key] || s.who0 || D.FLOW_WHO[s.id] || 'Packing team', hrs: hrs[key] !== undefined ? hrs[key] : (s.hrs0 !== undefined ? s.hrs0 : (D.FLOW_HRS[s.id] || 0)),
        n: count[s.id] || 0, lane: lane[s.id] || '', auto: auto, autoOn: auto.filter(function (a) { return a.on && !a.built; }).length, store: sid }); }); };
  // A workflow of a step that is in truth a built-in rule: one switch, read and written where the rule lives (Rules, Fulfilment), so the two can never disagree.
  D.FLOW_BUILT = { 'Send the tracking link': 'mail' };
  // The step a built-in rule is also a workflow of, for the boards that show the rule.
  D.ruleStep = function (id) { var a = Object.keys(D.FLOW_BUILT).filter(function (k) { return D.FLOW_BUILT[k] === id; })[0]; if (!a) { return ''; } return Object.keys(D.FLOW_AUTO).filter(function (s) { return D.FLOW_AUTO[s].indexOf(a) >= 0; })[0] || ''; };
  // Workflows a store can add to a step on Order flow: ready ones, or one with a name of its own. Kept in flowWf {store: [{id, step, t}]}.
  D.FLOW_WF = ['Tell the team in the notification centre', 'Email the buyer', 'Add a tag to the buyer', 'Add a task for the support team', 'Post to the team channel', 'Ask for a review after 7 days', 'Send the order to the accounting system'];
  D.flowSum = function (S, sid) { var f = D.flowNow(S, sid); return { steps: f.length, own: f.filter(function (s) { return s.own; }).length, plug: f.filter(function (s) { return s.plug; }).length, autos: f.reduce(function (a, s) { return a + s.autoOn; }, 0) }; };

  // Rules. The switches that live on the other boards, gathered: each one is read and written in the same place of the shared store as on its own board.
  // group, id, title, note, the board it lives on, how it is read. kind cfg: a setting of the store (D.cfg); kind key: a shared key that holds a map of switches.
  D.RULE_SRC = [
    ['Orders', 'autoCapture', 'Take the money when the order is placed', 'Settings', { cfg: 'autoCapture', d: true }], ['Orders', 'autoCancel', 'Cancel an order that is not paid', 'Settings', { cfg: 'autoCancel', d: true }],
    ['Orders', 'autoArchive', 'Archive an order 30 days after delivery', 'Settings', { cfg: 'autoArchive', d: true }], ['Orders', 'invoice', 'Make an invoice for every paid order', 'Settings', { cfg: 'invoice', d: 'notKiln' }],
    ['Stock', 'holdCart', 'Hold stock while the buyer pays', 'Settings', { cfg: 'holdCart', d: true }], ['Stock', 'backorder', 'Sell what is not on the shelf', 'Settings', { cfg: 'backorder', d: false }],
    ['Stock', 'hideOut', 'Hide a product that is sold out', 'Settings', { cfg: 'hideOut', d: false }], ['Stock', 'lowWarn', 'Warn the team when stock runs low', 'Settings', { cfg: 'lowWarn', d: true }],
    ['Sending', 'mail', 'Email the tracking link', 'Fulfilment', { key: 'shipRules', d: true }], ['Sending', 'slip', 'Print the packing slip with the label', 'Fulfilment', { key: 'shipRules', d: true }], ['Sending', 'sign', 'Ask for a signature on a costly parcel', 'Fulfilment', { key: 'shipRules', d: false }],
    ['Carts', 'r1', 'Remind a buyer 1 hour after a cart is left', 'Carts', { key: 'cartRules', d: true }], ['Carts', 'r2', 'Remind again after 24 hours, with a code', 'Carts', { key: 'cartRules', d: true }], ['Carts', 'r3', 'Remind a last time after 3 days', 'Carts', { key: 'cartRules', d: false }],
    ['Returns', 'restock', 'Put a returned item back on the shelf', 'Returns', { key: 'retRules', d: true }], ['Returns', 'auto', 'Accept a return that fits the rules by itself', 'Returns', { key: 'retRules', d: false }]];
  D.builtRules = function (S, sid) { S = S || {}; return D.RULE_SRC.map(function (r) { var how = r[4]; var d = how.d === 'notKiln' ? sid !== 'kiln' : how.d; var own = how.key ? (S[how.key + '@' + sid] || S[how.key] || {}) : {}; /* a switch kept as key@store: each store has its own */ var v = how.cfg ? D.cfg(S, sid, how.cfg, d) : (own[r[1]] === undefined ? d : own[r[1]]);
      var rm = (r[1] === 'r1' || r[1] === 'r2') && D.remindNow ? D.remindNow({ cRemind: S['cRemind@' + sid] || S.cRemind }) : null; /* the reminder times are set on Abandoned carts */ var title = !rm ? r[2] : (r[1] === 'r1' ? 'Remind a buyer ' + rm.firstT.replace(/^After /, '').replace(/^a /, '1 ') + ' after a cart is left' : 'Remind again ' + rm.secondT.toLowerCase() + (rm.code ? ', with a code' : ''));
      return { group: r[0], id: r[1], t: title, file: r[3], on: !!v, cfg: how.cfg || '', key: how.key ? how.key + '@' + sid : '', perStore: true, shared: false, auto: r[0] === 'Carts', step: D.ruleStep(r[1]) }; }); };
  // Who may change a built-in rule: every built-in rule belongs to one store and its admin changes it; only in All stores it is locked (open one store). '' when this person may.
  D.ruleLock = function (r, master) { return r.shared ? 'Each store has its own. Open one store to change it.' : ''; };
  // A custom rule: when something happens, if the conditions hold, then do. Made on the Rules board; the "then" runs as a workflow of Mishka Automation.
  // id, name, when (an event of D.EVENTS_OUT), if [[what, how, value]], then [text], on, times it ran in 30 days, minutes since it last ran
  D.RULES = {
    kiln: [['big', 'Check a large order by hand', 'order.paid', [['Order total', 'is over', 150]], ['Hold the order', 'Tell the team in the notification centre'], true, 7, 190], ['wholesale', 'No cash on delivery for a first order', 'order.placed', [['Buyer', 'has no order yet', '']], ['Hide the way to pay Cash on delivery'], true, 41, 35],
      ['fragile', 'Double box for anything fragile', 'order.paid', [['A product', 'is tagged', 'fragile']], ['Add the note "double box" to the packing slip'], true, 58, 22], ['late', 'Say sorry for a late parcel', 'order.shipped', [['Days on the road', 'is over', 6]], ['Email the buyer', 'Add the code SORRY10 to the email'], false, 0, 0]],
    matcha: [['fresh', 'Ship tea the same day', 'order.paid', [['A product', 'is in the collection', 'Fresh matcha']], ['Put the order first in the list to pack'], true, 23, 64], ['gift', 'Wrap a gift', 'order.paid', [['Order', 'has a note', '']], ['Add the note "wrap as a gift" to the packing slip'], true, 9, 310]],
    dar: [['cod', 'Call before sending a cash order', 'order.placed', [['Way to pay', 'is', 'Cash on delivery'], ['Order total', 'is over', 150]], ['Hold the order', 'Add a task for the support team'], true, 12, 85], ['roast', 'Roast to order', 'order.paid', [['A product', 'is tagged', 'roast to order']], ['Tell the roastery', 'Move the delivery promise by 1 day'], true, 31, 48],
      ['vip', 'Thank a returning buyer', 'order.delivered', [['Orders of the buyer', 'is over', 4]], ['Email the buyer a thank you with a code'], true, 6, 1440]] };
  // What a rule of the store can do, for the form of a rule: the usual steps, hiding a way to pay, and the steps the rules of the store already use, so each of them opens in the form as it is.
  D.ruleDo = function (sid) { var out = D.RULE_DO.concat(['Hide the way to pay Cash on delivery']); (D.RULES[sid] || []).forEach(function (r) { r[4].forEach(function (t) { if (out.indexOf(t) < 0) { out.push(t); } }); }); return out; };
  D.rulesNow = function (S, sid) { S = S || {}; var ch = S.rule || {}; return D.RULES[sid].concat((S.newRules || {})[sid] || []).filter(function (r) { return !(ch[sid + ':' + r[0]] || {}).gone; }).map(function (r) { var x = ch[sid + ':' + r[0]] || {};
      return { id: r[0], name: x.name || r[1], when: x.when || r[2], ifs: x.ifs || r[3], then: x.then || r[4], on: x.on === undefined ? r[5] : !!x.on, ran: r[6], last: r[7], store: sid, made: !!r[8] }; }); };
  // A rule counts as on only when it really runs: the cart reminders and the rules of your own run as workflows of Mishka Automation, so with the plugin off in the store they wait.
  // waits: switched on, but waiting for the plugin. Rules, Settings and the plugin board read this.
  D.ruleSum = function (S, sid) { var b = D.builtRules(S, sid); var c = D.rulesNow(S, sid); var auto = D.plugOn(S, sid, 'automation'); var runs = function (r) { return r.on && (auto || !(r.auto || r.ifs)); };
    var bOn = b.filter(runs).length; var cOn = c.filter(runs).length;
    return { built: b.length, builtOn: bOn, custom: c.length, customOn: cOn, on: bOn + cOn, all: b.length + c.length, auto: auto, waits: b.concat(c).filter(function (r) { return r.on && !runs(r); }).length }; };

  // Segments: a saved group of buyers, described by conditions. The size is counted from the same buyers as the Customers board, so it moves when they do.
  // A condition is [field, how, value]. Fields: n (orders), spent, avg, days (since the last order), group (best, back, fresh, risk, none), tag, mail (agreed to email), guest.
  D.SEG_FIELDS = [['n', 'Orders', 'num'], ['spent', 'Money spent', 'money'], ['avg', 'Average order', 'money'], ['days', 'Days since the last order', 'num'], ['group', 'Group', 'pick'], ['tag', 'Tag', 'text'], ['mail', 'Agreed to email', 'bool'], ['guest', 'Bought as a guest', 'bool']];
  D.SEG_HOW = { over: 'is over', under: 'is under', is: 'is', not: 'is not', has: 'has' };
  D.SEG_GROUPS = { best: 'Best buyers', back: 'Returning', fresh: 'New', risk: 'At risk', none: 'No order yet' }; // the words of Customers
  D.SEG_GROUP_RULE = { best: '7 orders or more', back: '2 orders or more', fresh: '1 order so far', risk: '2 or more, none for 45 days', none: 'Signed up only' }; // how Commerce puts a buyer in a group: Customers and Segments
  // id, name, what it is for, conditions, the stores it is made for ('*' is every store). Where a segment is used is read from the records that name it (D.segUses).
  D.SEGS = [['vip', 'Best buyers', 'Seven orders or more. Thank them first.', [['group', 'is', 'best']], '*', []],
    ['risk', 'Slipping away', 'Bought twice or more, then nothing for 45 days.', [['group', 'is', 'risk']], '*', []],
    ['once', 'Bought once', 'One order so far. The second one is the hardest.', [['n', 'is', 1]], '*', []],
    ['news', 'Wants email, has not bought', 'Agreed to email and has no order yet.', [['mail', 'is', true], ['n', 'is', 0]], '*', []],
    ['quiet', 'Buys, wants no email', 'Two orders or more, and said no to marketing email.', [['n', 'over', 1], ['mail', 'is', false]], '*', []],
    ['studio', 'Studios and shops', 'Tagged Studio: they buy for a place, not for a home.', [['tag', 'has', 'Studio']], 'kiln', []],
    ['club', 'Tea club', 'Tagged Tea club: a box every month.', [['tag', 'has', 'Tea club']], 'matcha', []],
    ['cafe', 'Cafes', 'Tagged Cafe: they order by the kilo.', [['tag', 'has', 'Cafe']], 'dar', []]];
  D.segMatch = function (row, conds) { var days = row.n ? row.last / 1440 : 99999; return conds.every(function (c) { if (c[0] === 'days' && !row.n) { return false; } // someone who never ordered has no last order to count from
      var v = c[0] === 'days' ? days : (c[0] === 'tag' ? row.tags : row[c[0]]);
      if (c[0] === 'tag') { var has = (v || []).some(function (t) { return String(t).toLowerCase() === String(c[2]).toLowerCase(); }); return c[1] === 'not' ? !has : has; }
      if (c[1] === 'over') { return Number(v) > Number(c[2]); } if (c[1] === 'under') { return Number(v) < Number(c[2]); } if (c[1] === 'not') { return v !== c[2]; } return v === c[2]; }); };
  D.segText = function (c, cur) { var f = D.SEG_FIELDS.filter(function (x) { return x[0] === c[0]; })[0] || [c[0], c[0], 'text']; var val = f[2] === 'money' ? D.fm(Number(c[2]) || 0, cur) : (f[2] === 'bool' ? (c[2] ? 'yes' : 'no') : (f[2] === 'pick' ? (D.SEG_GROUPS[c[2]] || c[2]) + (D.SEG_GROUP_RULE[c[2]] ? ' (' + D.SEG_GROUP_RULE[c[2]] + ')' : '') : String(c[2])));
    return f[1] + ' ' + (D.SEG_HOW[c[1]] || c[1]) + ' ' + val; };
  // Every segment with its buyers now. rows: D.custRows(sim, S). Changes live in seg {id: {name, gone}} and newSegs [[id, name, note, conds, store, []]].
  D.segsNow = function (sim, S, rows) { S = S || {}; rows = rows || D.buyersNow(sim, S); var ch = S.seg || {}; var total = rows.length;
    return D.SEGS.concat(S.newSegs || []).filter(function (g) { return !(ch[g[0]] || {}).gone && (g[4] === '*' || sim.ids.indexOf(g[4]) >= 0); }).map(function (g) { var x = ch[g[0]] || {}; var mine = rows.filter(function (r) { return (g[4] === '*' || r.store === g[4]) && D.segMatch(r, g[3]); });
      return { id: g[0], name: x.name || g[1], note: g[2], conds: g[3], store: g[4], uses: D.segUses(S, g[0], sim.ids), usesAll: D.segUses(S, g[0]), rows: mine, n: mine.length, share: total ? mine.length / total : 0, mail: mine.filter(function (r) { return r.mail; }).length, made: !!g[6] }; }); };
  // The records that use a segment: a discount only its buyers can use, a cart reminder that goes only to them. ids: the stores to look in (all when left out).
  // A discount names its segment in seg (a new one, or a change in disc {id: {seg}}); the sample ones are in D.SEG_DISC. A cart reminder in D.SEG_CART.
  D.SEG_DISC = { 'kiln-thanks': 'vip', 'matcha-thanks': 'vip', 'dar-thanks': 'vip', 'kiln-studio': 'studio' };
  D.SEG_CART = { r3: 'risk' };
  D.discSeg = function (d) { return d.seg !== undefined ? d.seg : (D.SEG_DISC[d.id] || ''); };
  D.segUses = function (S, id, ids) { S = S || {}; ids = ids || D.STORES.map(function (s) { return s.id; }); var ov = S.disc || {}; var out = [];
    ids.forEach(function (sid) { D.discBase(D.store(sid)).concat((S.newDiscs || []).filter(function (d) { return d.store === sid; })).forEach(function (d0) { var d = Object.assign({}, d0, ov[d0.id] || {}); if (d.deleted || D.discSeg(d) !== id) { return; }
      out.push({ board: 'Discounts', file: 'Discount', sel: { discount: d.id }, code: d.code || d.name, t: (d.code || d.name) + ' in ' + D.store(sid).name.replace(/\.$/, ''), n: d.name, store: sid }); }); });
    var cr = D.builtRules(S, ids[0]); Object.keys(D.SEG_CART).forEach(function (rid) { if (D.SEG_CART[rid] !== id) { return; } var r = cr.filter(function (x) { return x.id === rid; })[0];
      out.push({ board: 'Carts', file: 'Carts', sel: {}, code: 'The reminder after 3 days' + (r && r.on ? '' : ', off now'), t: 'The reminder after 3 days' + (r && r.on ? '' : ', off now'), n: r ? r.t : '', store: '*' }); });
    return out; };
  // A segment by its id, also one that is gone, for the boards that name it.
  D.segOf = function (S, id) { S = S || {}; var g = D.SEGS.concat(S.newSegs || []).filter(function (x) { return x[0] === id; })[0]; var x = (S.seg || {})[id] || {}; return !id ? null : { id: id, name: g ? (x.name || g[1]) : id, gone: !g || !!x.gone, store: g ? g[4] : '*' }; };
  D.segSum = function (sim, S) { var g = D.segsNow(sim, S); return { segs: g.length, used: g.filter(function (x) { return x.uses.length; }).length }; };

  // Import and export, the same on every board, so an ERP connector (SAP, a direct store delivery module) or a
  // spreadsheet can take every kind of record in and out. Formats and targets are a plugin point.
  D.IO_FMT = [['csv', 'CSV'], ['xlsx', 'Excel (.xlsx)'], ['json', 'JSON, as the API gives it'], ['erp', 'ERP connector plugin (SAP and others)']];
  D.io = function (H, o) {
    var sim = H.sim; var one = !!o.one; var noun = o.what; var cols = o.cols || ['Id', 'Name', 'State', 'Created', 'Changed'];
    var rows = [['all', one ? 'Only this ' + o.one : 'Everything, ' + D.many(o.all || 0, 'row')]];
    if (!one && o.shown !== undefined && o.shown !== o.all) { rows.push(['shown', 'What the filters show, ' + D.many(o.shown, 'row')]); }
    if (!one && o.picked) { rows.push(['picked', 'The ticked rows, ' + o.picked]); }
    var exportOnly = one || !!o.noImport; var fields = [];
    if (!one && !o.noImport) { fields.push({ k: 'do', label: 'What to do', kind: 'seg', val: 'export', cols: 2, span: 2, opts: [['export', 'Export', 'Take ' + noun + ' out as a file'], ['import', 'Import', 'Bring ' + noun + ' in from a file']] }); }
    fields.push({ k: 'rows', label: 'Which rows', kind: 'select', val: o.picked ? 'picked' : 'all', opts: rows, when: { k: 'do', is: 'export' } });
    fields.push({ k: 'fmt', label: 'Format', kind: 'select', val: 'csv', opts: D.IO_FMT, when: { k: 'do', is: 'export' }, help: 'A plugin can add a format or a place to send it to.' });
    fields.push({ k: 'cols', label: 'Columns', kind: 'multi', val: cols.slice(), opts: cols.map(function (c) { return [c, c]; }), span: 2, req: true, reqText: 'Pick at least one column.', when: { k: 'do', is: 'export' } });
    fields.push({ k: 'ids', label: 'Keep the ids in the file', kind: 'toggle', val: true, span: 2, note: exportOnly ? 'With them another system finds the same rows again.' : 'With them an import finds the same rows again, also in another system.', when: { k: 'do', is: 'export' } });
    if (!one && !o.noImport) {
      fields.push({ k: 'src', label: 'From', kind: 'select', val: 'file', opts: [['file', 'A file from this computer'], ['url', 'A link to a file'], ['erp', 'ERP connector plugin (SAP and others)']], when: { k: 'do', is: 'import' } });
      fields.push({ k: 'file', label: 'File or link', req: true, len: 120, ph: (o.file || 'rows') + '.csv', when: [{ k: 'do', is: 'import' }, { k: 'src', not: 'erp' }], check: function (v) { return /\.(csv|xlsx|json)(\?.*)?$/i.test(String(v).trim()) ? '' : 'A .csv, .xlsx or .json file.'; } }); // the ERP connector brings the rows itself: no file
      fields.push({ k: 'mode', label: 'Rows that already exist', kind: 'select', val: 'both', opts: [['both', 'Update them, and add the new ones'], ['add', 'Leave them, only add new ones'], ['upd', 'Update them, add nothing']], when: { k: 'do', is: 'import' } });
      fields.push({ k: 'key', label: 'Find a row by', kind: 'select', val: (o.match || ['Id'])[0], opts: (o.match || ['Id']).map(function (m) { return [m, m]; }), when: { k: 'do', is: 'import' } });
      fields.push({ k: 'dry', label: 'Try it first', kind: 'toggle', val: true, span: 2, note: 'Reads the file and says what would change. Nothing is saved.', when: { k: 'do', is: 'import' } });
    }
    fields.push({ k: 'about', kind: 'info', span: 2, label: exportOnly ? 'The file has the same shape as the API. A long export goes on in the background: it is listed in Activity of the CMS and the notification centre tells you when it ends.' : 'Every page of Commerce has this, with the same file shapes as the API. A long run goes on in the background: it is listed in Activity of the CMS and the notification centre tells you when it ends.' });
    H.forms.io = { title: one ? 'Export this ' + o.one : (exportOnly ? 'Export ' + noun : 'Import and export ' + noun), sub: sim.all ? (one ? 'One file with everything of this ' + o.one + '.' : (exportOnly ? 'All stores, in one file with a "store" column.' : 'All stores. An import goes into one store: the file names it in the "store" column.')) : 'In ' + sim.store.name.replace(/\.$/, '') + '.', icon: 'swap', w: 640, submit: 'Go on', busy: 'Working…', fields: fields,
      done: function (v) {
        var day = '2026-12-02'; var name = (o.file || 'rows') + '-' + (sim.all ? 'all' : sim.site) + '-' + day;
        if ((v.do || 'export') === 'export') { var n = one ? 1 : (v.rows === 'shown' ? o.shown : (v.rows === 'picked' ? (o.picked || 0) : (o.all || 0)));
          if (!n) { H.toast('Nothing to export: no row fits. Take a filter away or pick other rows.', { tone: 'warn' }); return; }
          if (v.fmt === 'erp') { H.toast('No ERP connector is installed. It is a plugin: once it is on, ' + noun + ' can go to SAP from here or on a schedule.', { tone: 'warn' }); return; }
          H.toast(name + '.' + v.fmt + ' is ready: ' + D.many(n, 'row') + ', ' + D.many((v.cols || []).length + (v.ids ? 1 : 0), 'column') + '.', { tone: 'ok' }); return; }
        if (v.src === 'erp') { H.toast('No ERP connector is installed. It is a plugin: once it is on, it brings ' + noun + ' in from SAP by itself.', { tone: 'warn' }); return; }
        var k = 0; String(v.file).split('').forEach(function (ch) { k = (k * 31 + ch.charCodeAt(0)) % 9973; }); var read = 12 + k % 60; var bad = k % 3; var upd = v.mode === 'add' ? 0 : Math.round(read * 0.4); var add = v.mode === 'upd' ? 0 : read - Math.round(read * 0.4) - bad;
        var what = D.many(read, 'row') + ' read: ' + add + ' to add, ' + upd + ' to update' + (bad ? ', ' + bad + ' with a problem (such as row ' + (3 + k % 9) + ': an empty ' + String(v.key).toLowerCase() + ')' : '') + '.';
        if (v.dry) { H.toast('A try only, nothing is saved. ' + what, { tone: bad ? 'warn' : 'info', ms: 9000 }); return; }
        H.toast('The import runs in the background. ' + what + ' The run is in Activity, and the notification centre tells you when it ends.', { tone: 'ok', ms: 9000 });
      } };
    return H.form('io', { do: 'export' });
  };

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
  [['ada', 'kiln', 'Ada Whitfield', 'ada.whitfield@example.com', 'No address given yet', 'Seattle', 'WA', '', 'US', 'United States', 0, 3, '', 'lead'], ['george', 'kiln', 'George Abara', 'george@abara.example', '88 Cedar Lane', 'Austin', 'TX', '78701', 'US', 'United States', 8, 310, '', 'quiet'], ['clara', 'kiln', 'Clara Jensen', 'clara.jensen@example.dk', 'Nansensgade 41', 'Copenhagen', '', '1366', 'DK', 'Denmark', 0, 190, '', 'quiet'],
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


  // Step 6, the boards "Plan and usage" and "On a phone": what only these two show.
  // What happens when a meter of a Mishka Cloud plan reaches its limit. The key is the id of a meter of D.useNow.
  D.USE_AT = { products: 'a new product cannot be added. What is on sale stays on sale.', staff: 'nobody new can be invited. The people who are in keep their access.', storage: 'new photos and files are refused. What is stored stays.',
    emails: 'order emails still go out. Marketing emails wait for the next month.', api: 'calls are slowed down for the rest of the day, never the checkout.' };
  D.USE_ICON = { products: 'box', staff: 'users', storage: 'photo', emails: 'mail', api: 'code' };
  D.USE_CAP = { products: 'products', staff: 'staff', storage: 'storageGb', emails: 'emails', api: 'api' }; // meter id to the key of D.PLAN_CAP
  // The card the bill of Mishka Cloud is charged to. It belongs to the owner of the install and is changed in the billing of Mishka Cloud.
  D.CLOUD_CARD = { brand: 'Visa', last: '4242', exp: '08/28', mail: 'billing@example.com', day: 'January 1', month: 'December 2026' };
  D.MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  // The day a bill of a month was charged: the first day of the month after it.
  D.billDay = function (month) { var i = D.MONTHS.indexOf(String(month).split(' ')[0]); return D.MONTHS[(i + 1) % 12] + ' 1'; };
  // Where help comes from on a self-hosted install: icon, title, note, what the button says, what happens.
  D.HELP = [['chat', 'The community', 'Questions and answers on the forum, free, read by the people who write Mishka.', 'Open the forum', 'The community forum opens in a new tab.'],
    ['git', 'Issues and code', 'A bug or an idea goes to the public repository. Everyone can read the code and send a change.', 'Open the repository', 'The repository of Mishka Commerce opens in a new tab.'],
    ['book', 'The docs', 'Guides for a shop owner and for a developer, one version for each release.', 'Open the docs', 'The docs of this version open in a new tab.'],
    ['shield', 'Paid support', 'A person of the Mishka team answers by email within a working day, under a contract for your install.', 'Ask for an offer', 'The request for paid support opens. Nothing is ordered yet.']];
  // What goes with a store when it moves from a self-hosted install to Mishka Cloud: icon, what, how.
  D.MOVE_STEPS = [['download', 'Export here', 'One file with everything of the store, made while the shop stays open.'], ['cloud', 'Check on Mishka Cloud', 'The store is built from the file. You look at it on a test address first.'], ['globe', 'Point the domain', 'The address moves when you say so. Buyers keep their sign-in and their order history.']];

  // On a phone. The bottom bar is the first level of the menu, "More" holds the rest with the second level under each entry.
  D.PHONE_TABS = [['overview', 'Overview', 'home', 'Main'], ['orders', 'Orders', 'receipt', 'Orders'], ['products', 'Products', 'box', 'Products'], ['customers', 'Customers', 'users', 'Customers'], ['more', 'More', 'menu', '']];
  // The shelf of a variant in the warehouse, the same one the pick list of Fulfilment prints.
  D.shelf = function (sku) { var h = 0; for (var i = 0; i < sku.length; i++) { h = (h * 31 + sku.charCodeAt(i)) % 997; } return 'ABCD'.charAt(h % 4) + (1 + h % 6) + '-' + (1 + (h >> 3) % 4); };
  // The rules of the phone layout, and what people do most with a phone in the hand.
  D.PHONE_RULES = [['menu', 'Two levels, both at the thumb', 'The bottom bar is the first level of the menu. "More" opens the rest as a sheet, with the second level under each entry.'], ['list', 'A table becomes cards', 'One record, one card: the two things you look for on top, the state as a pill, the rest behind a press.'],
    ['target', 'One main action at the thumb', 'The next thing to do with a record is one wide button at the bottom of the screen. Everything else is in a menu.'], ['layers', 'A form is a full sheet', 'A form slides up over the whole screen, one question group at a time, with Save always in reach.'],
    ['puzzle', 'The same plugin slots', 'A plugin that adds a card, a column or a step on the big screen shows it here too: a column becomes a line of the card.']];
  D.PHONE_WHO = [['box', 'A packer', ['Reads the pick list and ticks each line at the shelf', 'Scans the label and marks the parcel packed', 'Hands the parcels to the courier']], ['store', 'An owner', ['Looks at the sales of today', 'Answers what needs a look: a dispute, a return, a hold', 'Opens an order when a buyer writes']]];
  // What needs a look, in the order the Overview lists it: disputes, late orders, returns asked for, plugin updates (for a master), sold out, orders that wait for the payment, carts that were left.
  // A row: tone, icon, t (title), n (note), r (when or where), kind (order, ret, plug, out, pay, cart) and id (the order or return). The Overview and the phone read the same list.
  D.needsNow = function (sim, S) { var out = []; var add = function (tone, icon, t, n, r, kind, id) { out.push({ tone: tone, icon: icon, t: t, n: n, r: r, kind: kind, id: id || '' }); };
    sim.disputes.forEach(function (o) { add('bad', 'gavel', 'A dispute needs your answer', o.no + ' · ' + D.fm(o.total, o.cur) + ' is held by the bank', '6 days left', 'order', o.id); });
    /* a payment the provider marked: the same orders as the view "Risk to look at" of Orders */
    Object.keys(D.A_RISK || {}).forEach(function (id) { var o = D.order(id, sim); if (!o) { return; } var rk = D.aRisk(o, S); if (!rk.open) { return; } add(rk.held ? 'bad' : 'warn', 'shield', rk.held ? o.no + ' is held: the payment looks risky' : 'Look at the payment of ' + o.no, D.fm(o.total, o.cur) + ' · ' + rk.reasons[0], D.ago(o.ago), 'order', o.id); });
    sim.late.forEach(function (o) { var c = D.cust(o.cust); var hold = o.ful === 'hold'; add(hold ? 'bad' : 'warn', hold ? 'pause' : 'clock', hold ? o.no + ' is on hold' : o.no + ' is partly shipped', hold ? c.name + ' waits: ' + o.hold : c.name + ' still waits for ' + D.many(o.lines.filter(function (l) { return !l.sent; }).length, 'item'), D.ago(o.ago), 'order', o.id); });
    sim.returns.filter(function (r) { return r.state === 'requested'; }).forEach(function (r) { var o = D.order(r.order, sim); add('warn', 'undo', D.cust(o.cust).name + ' wants to send something back', o.no + ' · ' + r.why, D.ago(r.ago), 'ret', r.id); });
    var plugUp = D.plugsNow(S).filter(function (x) { return x.upd && (sim.all || x.stores.indexOf(sim.site) >= 0); });
    if (sim.master && plugUp.length) { add('info', 'puzzle', D.many(plugUp.length, 'plugin') + (plugUp.length === 1 ? ' has an update' : ' have an update'), plugUp.map(function (x) { return x.name + ' ' + x.next; }).join(' · '), 'Extend', 'plug'); }
    if (sim.out.length) { add('bad', 'box', D.many(sim.out.length, 'variant') + ' sold out', sim.out.slice(0, 2).map(function (v) { return v.name + ', ' + v.label; }).join(' · '), 'Stock', 'out'); }
    if (sim.awaiting) { add('warn', 'bank', D.many(sim.awaiting, 'order') + (sim.awaiting === 1 ? ' waits' : ' wait') + ' for the payment', 'A bank transfer or a payment at a shop. Nothing ships before the money arrives.', 'Orders', 'pay'); }
    var cs = D.cartStats(sim, S); var oc = cs.open;
    if (oc.length) { add('info', 'cart', D.many(oc.length, 'cart') + ' worth ' + sim.f(cs.openValue) + (oc.length === 1 ? ' was left' : ' were left'), oc.filter(function (c) { return !c.anon; }).length + ' of them gave an email, so a reminder can reach them', 'Carts', 'cart'); }
    return out; };

  // ---- The phone boards. One phone app is drawn on several boards: a screen lives on one board, and a press that leads to a screen of another board goes on there.
  // A screen: [its phone board, the tab of the bottom bar it belongs to, the board of the big screen, its name].
  D.PHONE_SCREENS = {
    overview: ['Mobile', 'overview', 'Main', 'Overview'], needs: ['Mobile', 'overview', 'Main', 'Needs a look'], orders: ['Mobile', 'orders', 'Orders', 'Orders'], order: ['Mobile', 'orders', 'Order', 'One order'], pack: ['Mobile', 'orders', 'Fulfilment', 'Packing'], products: ['Mobile', 'products', 'Products', 'Products'], customers: ['Mobile', 'customers', 'Customers', 'Customers'],
    live: ['MobSell', 'overview', 'Live', 'Live view'], lanes: ['MobSell', 'orders', 'Fulfilment', 'Fulfilment'], returns: ['MobSell', 'orders', 'Returns', 'Returns'], ret: ['MobSell', 'orders', 'Return', 'One return'], carts: ['MobSell', 'orders', 'Carts', 'Carts'], cart: ['MobSell', 'orders', 'Cart', 'One cart'],
    product: ['MobCat', 'products', 'Product', 'One product'], pnew: ['MobCat', 'products', 'ProductEdit', 'New product'], stock: ['MobCat', 'products', 'Stock', 'Stock'], cols: ['MobCat', 'products', 'Collections', 'Collections'], col: ['MobCat', 'products', 'Collection', 'One collection'],
    customer: ['MobBuy', 'customers', 'Customer', 'One customer'], segs: ['MobBuy', 'customers', 'Segments', 'Segments'], discs: ['MobBuy', 'more', 'Discounts', 'Discounts'], disc: ['MobBuy', 'more', 'Discount', 'One discount'],
    shipping: ['MobSet', 'more', 'Shipping', 'Shipping'], zone: ['MobSet', 'more', 'Zone', 'One zone'], pays: ['MobSet', 'more', 'Providers', 'Payments'], provider: ['MobSet', 'more', 'Provider', 'One provider'], tax: ['MobSet', 'more', 'Tax', 'Tax'], payouts: ['MobSet', 'more', 'Payouts', 'Payouts'], front: ['MobSet', 'more', 'Kit', 'Storefront'], langs: ['MobSet', 'more', 'Languages', 'Languages'], mails: ['MobSet', 'more', 'Emails', 'Emails'], settings: ['MobSet', 'more', 'Settings', 'Settings'],
    plugs: ['MobExt', 'more', 'Modules', 'Extend'], plug: ['MobExt', 'more', 'Module', 'One plugin'], flow: ['MobExt', 'more', 'Flow', 'Order flow'], rules: ['MobExt', 'more', 'Rules', 'Rules'], fields: ['MobExt', 'more', 'Fields', 'Custom fields'], dev: ['MobExt', 'more', 'Developers', 'Developers'], stores: ['MobExt', 'more', 'Stores', 'Stores'], store: ['MobExt', 'more', 'Store', 'One store'], plan: ['MobExt', 'more', 'Plan', 'Plan'] };
  // The phone boards in their order: file, short name, what is on it. D.PHONE_DRAWN: the ones that are drawn (a screen of a board that is not drawn yet opens its big screen).
  D.PHONE_BOARDS = [['Mobile', 'The day', 'Overview, what needs a look, orders, one order, packing, products, customers'], ['MobSell', 'Selling', 'Live view, fulfilment and hand-over, returns, carts'], ['MobCat', 'Catalogue', 'One product, a new product from the camera, stock and counting, collections'],
    ['MobBuy', 'Buyers and offers', 'One customer, segments, discounts and one discount'], ['MobSet', 'Set-up', 'Shipping, payments, tax, payouts, storefront, languages, emails, settings'], ['MobExt', 'Extend and stores', 'Plugins, order flow, rules, custom fields, developers, stores and the plan']];
  D.PHONE_DRAWN = ['Mobile', 'MobSell', 'MobCat', 'MobBuy', 'MobSet', 'MobExt'];
  // "More": label, icon, screen, [second level: label, screen, master only]. Under the first level: the screens that hang under a tab.
  D.PHONE_MENU = [['Discounts', 'tag', 'discs', []], ['Shipping', 'truck', 'shipping', []], ['Payments', 'card', 'pays', [['Tax', 'tax'], ['Payouts', 'payouts']]], ['Storefront', 'layout', 'front', [['Languages', 'langs'], ['Emails', 'mails']]],
    ['Extend', 'puzzle', 'plugs', [['Order flow', 'flow'], ['Rules', 'rules'], ['Custom fields', 'fields'], ['Developers', 'dev']]], ['Settings', 'cog', 'settings', [['Stores', 'stores', true], ['Plan', 'plan']]]];
  D.PHONE_UNDER = { overview: [['Live view', 'live']], orders: [['Fulfilment', 'lanes'], ['Returns', 'returns'], ['Carts', 'carts']], products: [['Collections', 'cols'], ['Stock', 'stock']], customers: [['Segments', 'segs']] };
  // The shared part of a phone board. o: { here: its file, def: the first screen of each of the four phones }.
  // Page state of a phone i: 'ms'+i its screen, 'mo'+i the record it shows, 'mb'+i where "More" goes back to. The first phone takes the hints `ph` (screen) and `id` (record) of a press on another phone board.
  D.phoneKit = function (H, o) {
    var sim = H.sim; var S = H.S; var P = H.P; var all = sim.all; var st0 = sim.store; var master = !!sim.master; var cloud = !!sim.cloud; var SC = D.PHONE_SCREENS; var here = o.here; var DEF = o.def;
    var drawn = function (b) { return D.PHONE_DRAWN.indexOf(b) >= 0; }; var nameOf = function (b) { var x = D.PHONE_BOARDS.filter(function (y) { return y[0] === b; })[0]; return x ? x[1] : b; };
    var mine = function (s) { return s === 'more' || (!!SC[s] && SC[s][0] === here); };
    var scr = function (i) { var s = i === 0 ? H.pick('ms0', 'ph', DEF[0]) : H.val('ms' + i, DEF[i]); return mine(s) ? s : DEF[i]; };
    var id = function (i) { return i === 0 ? H.pick('mo0', 'id', '') : H.val('mo' + i, ''); };
    var to = function (i, s, rec) { return function () { var p = {}; p['ms' + i] = s; if (rec) { p['mo' + i] = rec; } if (s === 'more') { var c = scr(i); p['mb' + i] = c === 'more' ? DEF[i] : c; } H.set(p); }; };
    // Where a press leads: inside this phone, to the phone board that holds the screen, or (while that board is not drawn) to the big screen.
    var jump = function (i, s, rec) { var d = SC[s];
      if (d && d[0] === here) { return { isIn: true, isOut: false, ext: false, href: '', tip: '', go: to(i, s, rec) }; }
      if (d && drawn(d[0])) { return { isIn: false, isOut: true, ext: false, href: d[0] + '.dc.html', tip: 'Goes on with the phone board "' + nameOf(d[0]) + '"', go: H.go({}, { ph: s, id: rec || '' }) }; }
      return { isIn: false, isOut: true, ext: true, href: (d ? d[2] : 'Main') + '.dc.html', tip: 'Opens on the big screen', go: H.go({}) }; };
    var needs = D.needsNow(sim, S); var storeT = all ? 'All stores, seen as master' : st0.name;
    var LOCK = 'Only the owner of this install, a master user of the CMS, opens Stores. Ask them if it is needed.';
    var tabs = function (i, s) { var root = s === 'more' ? 'more' : (SC[s] ? SC[s][1] : '');
      return D.PHONE_TABS.map(function (t) { var on = root === t[0]; var n = t[0] === 'orders' ? sim.menu.toShip : 0; var j = t[0] === 'more' ? { isIn: true, isOut: false, href: '', tip: '', go: to(i, 'more') } : jump(i, t[0]);
        return { label: t[1], icon: P[t[2]], on: on, fg: on ? '#4f4bcc' : '#6f6d68', bg: on ? '#eeedfb' : 'transparent', hasN: n > 0, n: String(n), pick: j.go, isIn: j.isIn, isOut: j.isOut, href: j.href, tip: j.tip }; }); };
    // What every screen starts from: the status bar, the header, the chips row, the bottom bar and the caption, all empty or off.
    var frame = function (i, s) { return { i: i, no: String(i + 1), time: D.date(0, true).slice(-5), store: storeT, isAll: all, tile: all ? '#f2f1fc' : st0.tile, ink: all ? '#4f4bcc' : st0.ink, icon: all ? P.store : (P[st0.icon] || P.store), topBg: s === 'more' ? '#8a8985' : '#ffffff', topFg: s === 'more' ? '#ffffff' : '#17161a',
      bell: H.say('The notification centre of the CMS opens as a full sheet, with the notices of Commerce on top.', { tone: 'info' }), hasBell: needs.length > 0, bellN: String(needs.length), tabs: tabs(i, s),
      hasHead: true, hasBack: false, noBack: true, back: function () {}, backT: 'Back', title: '', hasSubs: false, chips: [], subBtns: [], subLinks: [],
      isMore: false, closeMore: function () {}, mode: '', modeHref: 'Plan.dc.html', modeGo: H.go({}), more: [], hasPlugTab: false, plugT: '', plugN: '', plugHref: 'Modules.dc.html', plugGo: H.go({}), capT: '', capN: '', capHref: 'Main.dc.html', capLink: '', capGo: H.go({}) }; };
    var back = function (i, s, rec, word) { return { hasBack: true, noBack: false, back: to(i, s, rec), backT: 'Back to ' + (word || (SC[s] ? SC[s][3].toLowerCase() : 'the list')) }; };
    // The chips that hang under a tab (Fulfilment, Returns and Carts under Orders): a button inside this phone, or a link that goes on elsewhere.
    var under = function (i, key, skip) { var btns = []; var links = [];
      (D.PHONE_UNDER[key] || []).forEach(function (x) { if (skip && skip.indexOf(x[1]) >= 0) { return; } var j = jump(i, x[1]); if (j.isIn) { btns.push({ label: x[0], go: j.go }); } else { links.push({ label: x[0], href: j.href, go: j.go, ext: j.ext, tip: j.tip }); } });
      return { hasSubs: true, subBtns: btns, subLinks: links }; };
    // "More": the rest of the menu as a sheet, the second level under each entry.
    var more = function (i) { var plugTab = D.plugOn(S, all ? 'kiln' : st0.id, 'reviews'); var pj = jump(i, 'plug', 'reviews');
      return { isMore: true, hasHead: false, closeMore: to(i, H.val('mb' + i, DEF[i] === 'more' ? 'overview' : DEF[i])), mode: cloud ? (all ? 'On Mishka Cloud' : D.PLANS[st0.plan].name + ' plan, Mishka Cloud') : 'On your own server', modeHref: jump(i, 'plan').href, modeGo: jump(i, 'plan').go,
        more: D.PHONE_MENU.map(function (m) { var j = jump(i, m[2]); return { label: m[0], icon: P[m[1]] || P.dots, href: j.href, go: j.go, isIn: j.isIn, isOut: j.isOut, hasKids: m[3].length > 0,
          kids: m[3].map(function (k) { var lock = !!k[2] && !master; var kj = jump(i, k[1]); return { label: k[0], href: kj.href, isLink: !lock && kj.isOut, isBtn: !lock && kj.isIn, isLock: lock, go: lock ? H.say(LOCK, { tone: 'info' }) : kj.go }; }) }; }),
        hasPlugTab: plugTab, plugT: 'Reviews', plugN: 'A tab added by the plugin Product reviews', plugHref: pj.isIn ? 'Module.dc.html' : pj.href, plugGo: pj.isIn ? H.go({ plug: 'reviews' }) : (pj.ext ? H.go({ plug: 'reviews' }) : pj.go) }; };
    // The caption under a phone: [title, note, board of the big screen, link text, sel, hint].
    var cap = function (v, c) { return Object.assign(v, { capT: c[0], capN: c[1], capHref: c[2] + '.dc.html', capLink: c[3], capGo: H.go(c[4] || {}, c[5] || {}) }); };
    // The other phone boards, for the card under the phones.
    var boards = D.PHONE_BOARDS.map(function (b, k) { var on = b[0] === here; var dr = drawn(b[0]); return { no: String(k + 1), t: b[1], n: b[2], on: on, isLink: dr && !on, isHere: on, isSoon: !dr, href: b[0] + '.dc.html', go: H.go({}), bg: on ? '#f2f1fc' : '#ffffff', bd: on ? '#dcdaf7' : '#ecebe6' }; });
    var again = function () { var p = { mpk: {} }; [0, 1, 2, 3].forEach(function (i) { p['ms' + i] = DEF[i]; p['mo' + i] = ''; p['mf' + i] = ''; p['mb' + i] = ''; }); H.set(p); H.toast('The four phones are back on their first screens.', { tone: 'info' }); };
    return { scr: scr, id: id, to: to, jump: jump, frame: frame, back: back, under: under, more: more, cap: cap, boards: boards, again: again, needs: needs, storeT: storeT, mine: mine };
  };

  // On a phone, the catalogue: what only the phone board MobCat shows.
  // Buyers who pressed "Tell me when it is back" on a sold out variant. The CMS mailer writes to them when stock arrives, so nobody waits for a variant that can be bought.
  D.waiters = function (sku, avail) { if (avail > 0) { return 0; } var h = 7; for (var i = 0; i < sku.length; i++) { h = (h * 29 + sku.charCodeAt(i)) % 991; } return 2 + h % 5; };
  // What Mishka Automation drafts from the photo of a new product, for each store: name in English, name in the first language of the store, line under the name, text in the first language.
  D.PHONE_DRAFT = {
    kiln: ['Stoneware candle holder', '', 'For a dinner candle, glazed inside', 'A small candle holder, thrown from the same speckled stoneware as our mugs. The glaze inside catches the wax, so it wipes clean.'],
    matcha: ['Matcha sifter', '茶こし', '抹茶用、ステンレス', '抹茶のだまを取る小さな茶こしです。茶碗や棗の上に置いて使えます。'],
    dar: ['Green cardamom pods', 'هيل أخضر', '١٠٠ غرام، حب كامل', 'هيل أخضر كامل يطحن طازجا للدلة. نعبئه بكميات صغيرة ليحافظ على رائحته.']
  };
  // The options a store uses already, for the suggestions of the wizard: [[option, [its values]]]. A store with no option yet gets Size.
  D.optHints = function (sid) { var out = []; var at = {};
    D.products.forEach(function (p) { if (p.store !== sid) { return; } (p.opts || []).forEach(function (o, i) { if (at[o] === undefined) { at[o] = out.length; out.push([o, []]); } var vals = out[at[o]][1];
      p.variants.forEach(function (v) { var part = (v.label.split(' / ')[i] || '').trim(); if (part && vals.indexOf(part) < 0 && vals.length < 6) { vals.push(part); } }); }); });
    if (at.Size === undefined) { out.push(['Size', ['Small', 'Medium', 'Large']]); } if (at.Colour === undefined && out.length < 4) { out.push(['Colour', ['White', 'Black', 'Green']]); }
    return out.slice(0, 4); };

  // Step 4: how a store ships, is paid, taxes, pays out, shows itself and speaks. A setting belongs to one store.
  // What an admin changes here lives in the shared store as cfg {store: {key: value}}, so every board shows it.
  D.cfg = function (S, sid, k, d) { var c = ((S && S.cfg) || {})[sid] || {}; return c[k] === undefined ? d : c[k]; };
  D.cfgPut = function (H, sid, patch, text, tone) { var all = Object.assign({}, H.now().cfg || {}); var was = all[sid] || {}; all[sid] = Object.assign({}, was, patch); H.put({ cfg: all });
    if (text) { H.toast(text, { tone: tone || 'ok', undo: function () { var a = Object.assign({}, H.now().cfg || {}); var c = Object.assign({}, a[sid] || {}); // Undo gives back only the keys of this change, so a later change stays
      Object.keys(patch).forEach(function (k) { if (was[k] === undefined) { delete c[k]; } else { c[k] = was[k]; } }); a[sid] = c; H.swap({ cfg: a }); } }); } };
  // The store a settings board works on. A master in "All stores" picks it on the board, as in Blog and Documents.
  D.setStore = function (H) { var sim = H.sim; var kept = (H.S.sst && D.STORES.filter(function (x) { return x.id === H.S.sst; }).length) ? H.S.sst : 'kiln'; // the store a master picked is kept across the settings boards
    var sid = sim.all ? H.val('sst', kept) : sim.site; var s = D.store(sid);
    return { s: s, sid: sid, v: sim.per[sid], show: sim.all, seg: sim.all ? H.seg('sst', D.STORES.map(function (x) { return [x.id, x.name]; }), kept, function (id) { H.put({ sst: id }); }) : [], name: s.name.replace(/\.$/, ''), m: function (n) { return D.fm(n, s.cur); },
      get: function (k, d) { return D.cfg(H.S, sid, k, d); }, put: function (patch, text, tone) { D.cfgPut(H, sid, patch, text, tone); } }; };
  // A list of switches: [key, title, note, on by default].
  D.togs = function (H, sid, defs) { return defs.map(function (d) { var on = !!D.cfg(H.S, sid, d[0], d[3]);
    return { k: d[0], t: d[1], n: d[2], on: on ? 'true' : 'false', isOn: on, track: on ? '#5b57d6' : '#d9d6ce', knob: on ? '18px' : '2px', flip: function () { var p = {}; p[d[0]] = !on; D.cfgPut(H, sid, p, d[1] + (on ? ': off now.' : ': on now.')); } }; }); };
  // One count for every board that names them (Shipping, Payments, Storefront, Languages, Emails, Settings): a board never counts these itself.
  // Every language a store can have: the ones of the three stores and the ones Languages can add. [name, code, right to left]
  D.LANGS = [['English', 'en'], ['Español', 'es'], ['日本語', 'ja'], ['العربية', 'ar', true], ['Français', 'fr'], ['Deutsch', 'de'], ['한국어', 'ko'], ['Italiano', 'it'], ['Português', 'pt'], ['Nederlands', 'nl'], ['Türkçe', 'tr'], ['中文', 'zh']];
  D.LANGCODE = {}; D.LANGNAME = {}; D.LANGS.forEach(function (l) { D.LANGCODE[l[0]] = l[1]; D.LANGNAME[l[1]] = l[0]; });
  // Two kinds of text. Fixed texts (buttons, the checkout, the cart, the first wording of the emails) come from the Gettext catalog of the site:
  // Commerce uses the Gettext backend Mishka CMS is set to, and the catalog is compiled into the release. Texts of the store (products, pages, changed emails) live in the database.
  // How many fixed texts each language has in the catalog, out of D.FIXED_ALL. A text that is not there is shown in English.
  D.FIXED_ALL = 1248;
  D.FIXED = { en: 1248, es: 1248, ja: 1248, ar: 1248, fr: 1196, de: 1221, ko: 1102, it: 1180, pt: 1164, nl: 1090, tr: 1048, zh: 1133 };
  D.fixedTexts = function (S, sid) { return D.langsNow(S, sid).map(function (name) { var code = D.LANGCODE[name] || 'en'; var n = D.FIXED[code] === undefined ? 0 : D.FIXED[code]; return { lang: name, code: code, n: n, miss: D.FIXED_ALL - n, pct: Math.round(n / D.FIXED_ALL * 100), full: n >= D.FIXED_ALL }; }); };
  D.langRtl = function (name) { return D.LANGS.some(function (l) { return l[0] === name && l[2]; }); };
  // The languages of a store with the ones added on Languages, the main one first.
  // The codes of the languages added on Languages: one key for each, so an Undo of one leaves the others.
  D.langsAdded = function (S, sid) { var base = D.store(sid).langs; return D.LANGS.filter(function (l) { return base.indexOf(l[0]) < 0 && D.cfg(S, sid, 'lang:' + l[1], false); }).map(function (l) { return l[1]; }); };
  D.langsNow = function (S, sid) { var all = D.store(sid).langs.concat(D.langsAdded(S, sid).map(function (c) { return D.LANGNAME[c] || c; })).filter(function (x, i, a) { return a.indexOf(x) === i; });
    var main = D.LANGNAME[D.cfg(S, sid, 'mainLang', '')]; return all.indexOf(main) > 0 ? [main].concat(all.filter(function (x) { return x !== main; })) : all; };
  // The main language of a store, with a change made on Languages: addresses without a prefix show it.
  D.langMain = function (S, sid) { return D.langsNow(S, sid)[0]; };
  // The words of a shop address in each language, so every part of an address is in the language of the visitor.
  D.PATHWORD = { en: ['shop', 'c', 'cart', 'checkout', 'orders', 'account', 'returns', 'product', 'collection', 'number'], es: ['tienda', 'coleccion', 'carrito', 'pago', 'pedidos', 'cuenta', 'devoluciones', 'producto', 'coleccion', 'numero'],
    ja: ['ショップ', 'コレクション', 'カート', 'レジ', '注文', 'アカウント', '返品', '商品', 'コレクション', '番号'], ar: ['متجر', 'مجموعة', 'سلة', 'دفع', 'طلبات', 'حساب', 'إرجاع', 'منتج', 'مجموعة', 'رقم'],
    fr: ['boutique', 'collection', 'panier', 'paiement', 'commandes', 'compte', 'retours', 'produit', 'collection', 'numero'], de: ['shop', 'kollektion', 'warenkorb', 'kasse', 'bestellungen', 'konto', 'retouren', 'produkt', 'kollektion', 'nummer'],
    ko: ['상점', '컬렉션', '장바구니', '결제', '주문', '계정', '반품', '상품', '컬렉션', '번호'], it: ['negozio', 'collezione', 'carrello', 'cassa', 'ordini', 'account', 'resi', 'prodotto', 'collezione', 'numero'],
    pt: ['loja', 'colecao', 'carrinho', 'finalizar', 'pedidos', 'conta', 'devolucoes', 'produto', 'colecao', 'numero'], nl: ['winkel', 'collectie', 'winkelwagen', 'afrekenen', 'bestellingen', 'account', 'retouren', 'product', 'collectie', 'nummer'],
    tr: ['magaza', 'koleksiyon', 'sepet', 'odeme', 'siparisler', 'hesap', 'iadeler', 'urun', 'koleksiyon', 'numara'], zh: ['商店', '系列', '购物车', '结账', '订单', '账户', '退货', '商品', '系列', '编号'] };
  // A shop address (written in English, as in D.SHOP_PAGES) in one language of a store: the prefix of the language, then every part in its words.
  D.langPrefix = function (S, sid, name) { return name === D.langMain(S, sid) ? '' : '/' + (D.LANGCODE[name] || 'en'); };
  D.shopPath = function (S, sid, name, path) { var en = D.PATHWORD.en; var w = D.PATHWORD[D.LANGCODE[name]] || en;
    return D.langPrefix(S, sid, name) + String(path).replace(/[^/{}]+/g, function (part) { var i = en.indexOf(part); return i < 0 ? part : w[i]; }); };
  D.setupSum = function (S, sid) { var zones = D.zonesNow(S, sid).filter(function (z) { return z.on; }); var provs = D.provsNow(S, sid).filter(function (p) { return p.on; });
    return { zones: zones.length, rates: zones.reduce(function (a, z) { return a + z.rates.filter(function (r) { return r.on; }).length; }, 0), ways: D.methodsNow(S, sid).filter(function (w) { return w.on; }).length, provs: provs.length, provNames: provs.map(function (p) { return p.name; }), langs: D.langsNow(S, sid) }; };
  D.pct1 = function (n) { return (Math.round(n * 10) / 10).toFixed(1) + '%'; };

  // Storefront: Commerce ships blocks for the page builder and makes its pages as CMS pages, like Blog and Documents.
  D.BLOCKS = [['grid', 'Product grid', 'Products of a collection, with filters and sort', 'grid', ['Shop', 'Home'], ''], ['feature', 'Featured product', 'One product, large, with its buy button', 'star', ['Home'], ''], ['product', 'Product page', 'Photos, variants, price, stock and the buy button', 'box', ['Product'], ''],
    ['cols', 'Collection list', 'The collections as cards', 'layers', ['Home', 'Shop'], ''], ['search', 'Shop search', 'Finds products while typing', 'search', ['Shop'], ''], ['cart', 'Cart drawer', 'Slides in from the side on every page', 'cart', ['Every page'], ''],
    ['checkout', 'Checkout', 'Address, delivery, payment, in one page', 'card', ['Checkout'], ''], ['status', 'Order status', 'Where the parcel is, with returns', 'truck', ['Order status'], ''], ['account', 'Buyer account', 'Orders, addresses and returns of a signed-in buyer', 'user', ['Account'], ''],
    ['stars', 'Stars and reviews', 'The rating of a product and what buyers wrote', 'star', ['Product'], 'Product reviews'], ['gift', 'Gift note field', 'A note for the person who gets the parcel', 'gift', ['Checkout'], 'Gift notes']];
  D.SHOP_PAGES = [['Shop', '/shop', 'grid, search, cols', 'live'], ['Product', '/shop/{product}', 'product, stars', 'live'], ['Collection', '/shop/c/{collection}', 'grid', 'live'], ['Cart', '/cart', 'cart', 'live'], ['Checkout', '/checkout', 'checkout, gift', 'live'], ['Order status', '/orders/{number}', 'status', 'live'], ['Account', '/account', 'account', 'live'], ['Returns', '/returns', 'status', 'draft']];

  // Languages and the money a buyer sees. A store charges in one currency and can show others.
  D.SHOWCUR = { kiln: [['CAD', 'CA$', 1.37, 2, 9], ['EUR', '€', 0.92, 2, 5], ['GBP', '£', 0.79, 2, 4]], matcha: [['USD', '$', 0.0066, 2, 14], ['EUR', '€', 0.0061, 2, 6]], dar: [['SAR', 'SAR ', 1.02, 0, 14], ['USD', '$', 0.2723, 2, 5]] };
  D.langStats = function (sim, sid, S) { var s = D.store(sid); var prods = D.prodsNow(S).filter(function (p) { return p.store === sid && p.status !== 'archived'; });
    return s.langs.map(function (l, i) { var ok = 0, part = 0, missing = [];
      prods.forEach(function (p) { var st = D.langsOf(p)[i]; if (st.ok) { ok++; } else { if (st.part) { part++; } missing.push({ id: p.id, name: p.name, miss: st.miss }); } });
      return { lang: l, code: D.LANGCODE[l] || 'en', main: i === 0, rtl: l === 'العربية', ok: ok, part: part, total: prods.length, missing: missing, pct: Math.round(ok / Math.max(1, prods.length) * 100) }; }); };

  // Emails a store sends by itself. id, name, when it goes, sent for each 100 orders, opened %, on by default, icon, group
  D.MAILS = [['confirm', 'Order confirmed', 'Right after the payment', 100, 74, true, 'receipt', 'Orders'], ['wait', 'We wait for your payment', 'Bank transfer and pay-at-a-store orders', 9, 81, true, 'clock', 'Orders'], ['shipped', 'Your parcel is on its way', 'When the parcel is handed over, with the tracking link', 93, 79, true, 'truck', 'Orders'],
    ['delivered', 'It has arrived', 'When the courier reports the delivery', 90, 52, true, 'home', 'Orders'], ['refund', 'Your refund is sent', 'When a refund is made', 3, 88, true, 'undo', 'Money'], ['payfail', 'The payment did not work', 'With a link to pay again, good for 24 hours', 2, 69, true, 'warn', 'Money'],
    ['retok', 'Your return is approved', 'With the label to send it back', 2, 91, true, 'box', 'Returns'], ['cart1', 'You left something, 1 hour', 'First reminder of a cart with an email', 11, 46, true, 'cart', 'Carts'], ['cart2', 'Still thinking, 24 hours', 'Second reminder', 8, 38, true, 'cart', 'Carts'],
    ['cart3', 'A small thank you, 3 days', 'Third reminder, with a code if you set one', 6, 41, false, 'tag', 'Carts'], ['welcome', 'Welcome', 'After the first order, with the code for the next one', 31, 63, true, 'spark', 'Buyers'], ['review', 'How do you like it?', 'Seven days after delivery, added by Product reviews', 62, 34, true, 'star', 'Buyers']];
  D.MAILTXT = { en: ['Thank you for your order', 'We are packing it now. You get another email when it leaves.', 'See the order', 'Questions? Answer this email.', 'ltr'], es: ['Gracias por tu pedido', 'Lo estamos preparando. Recibirás otro correo cuando salga.', 'Ver el pedido', '¿Dudas? Responde a este correo.', 'ltr'],
    ja: ['ご注文ありがとうございます', 'ただいま発送の準備をしています。発送時にもう一度メールをお送りします。', '注文を見る', 'ご質問はこのメールにご返信ください。', 'ltr'], ar: ['شكرا لطلبك', 'نجهز طلبك الآن. سنرسل لك رسالة أخرى عند الشحن.', 'عرض الطلب', 'لديك سؤال؟ أجب على هذه الرسالة.', 'rtl'] };
  D.MAILFROM = { kiln: ['Kiln & Co.', 'hello@kilnandco.example'], matcha: ['抹茶堂 Matcha-dō', 'shop@matchado.example'], dar: ['دار البن Dar Al-Bunn', 'orders@daralbunn.example'] };

  // The details of a store, as Settings shows them.
  D.STOREINFO = { kiln: { legal: 'Kiln and Company LLC', addr: '1420 SE Alder Street, Portland, OR 97214, United States', tz: 'Pacific Time, Portland', unit: 'Ounces and pounds', phone: '+1 503 555 0142' },
    matcha: { legal: '株式会社抹茶堂', addr: '京都市中京区 寺町通 二条下ル 604-0931', tz: 'Japan Time, Tokyo', unit: 'Grams and kilograms', phone: '+81 75 555 0188' },
    dar: { legal: 'Dar Al-Bunn Trading LLC', addr: 'Al Quoz Industrial Area 3, Dubai, United Arab Emirates', tz: 'Gulf Time, Dubai', unit: 'Grams and kilograms', phone: '+971 4 555 0167' } };

  // Shipping. A zone is a group of countries with its own rates. The rates are the ones the orders were charged with.
  D.COUNTRIES = [['US', 'United States', 'Americas'], ['CA', 'Canada', 'Americas'], ['MX', 'Mexico', 'Americas'], ['BR', 'Brazil', 'Americas'], ['CL', 'Chile', 'Americas'], ['GB', 'United Kingdom', 'Europe'], ['IE', 'Ireland', 'Europe'], ['DE', 'Germany', 'Europe'], ['FR', 'France', 'Europe'],
    ['NL', 'Netherlands', 'Europe'], ['BE', 'Belgium', 'Europe'], ['ES', 'Spain', 'Europe'], ['IT', 'Italy', 'Europe'], ['PT', 'Portugal', 'Europe'], ['SE', 'Sweden', 'Europe'], ['DK', 'Denmark', 'Europe'], ['NO', 'Norway', 'Europe'], ['FI', 'Finland', 'Europe'], ['CH', 'Switzerland', 'Europe'],
    ['AT', 'Austria', 'Europe'], ['PL', 'Poland', 'Europe'], ['CZ', 'Czechia', 'Europe'], ['GR', 'Greece', 'Europe'], ['TR', 'Türkiye', 'Europe'], ['JP', 'Japan', 'Asia'], ['KR', 'South Korea', 'Asia'], ['TW', 'Taiwan', 'Asia'], ['SG', 'Singapore', 'Asia'], ['HK', 'Hong Kong', 'Asia'], ['TH', 'Thailand', 'Asia'],
    ['MY', 'Malaysia', 'Asia'], ['IN', 'India', 'Asia'], ['AU', 'Australia', 'Oceania'], ['NZ', 'New Zealand', 'Oceania'], ['AE', 'United Arab Emirates', 'Gulf'], ['SA', 'Saudi Arabia', 'Gulf'], ['QA', 'Qatar', 'Gulf'], ['KW', 'Kuwait', 'Gulf'], ['BH', 'Bahrain', 'Gulf'], ['OM', 'Oman', 'Gulf'],
    ['EG', 'Egypt', 'Africa'], ['MA', 'Morocco', 'Africa'], ['ZA', 'South Africa', 'Africa'], ['KE', 'Kenya', 'Africa']];
  D.country = function (cc) { var c = D.COUNTRIES.filter(function (x) { return x[0] === cc; })[0]; return c ? c[1] : cc; };
  // id, name, countries, rate ids of D.SHIP, share of parcels in 30 days, days on the road, tile, ink
  D.ZONES = {
    kiln: [['us', 'United States', ['US'], ['std', 'exp'], 78, 3.4, '#fbf0e3', '#8a5a00'], ['ca', 'Canada', ['CA'], ['ca'], 9, 7.1, '#fbeef1', '#a23a52'], ['world', 'Rest of the world', ['GB', 'DE', 'AU', 'FR', 'NL', 'JP', 'IE', 'SE', 'NZ', 'SG'], ['intl'], 13, 10.6, '#eef1fb', '#3d55b8']],
    matcha: [['jp', 'Japan', ['JP'], ['std'], 71, 1.4, '#e9f6ef', '#177a53'], ['world', 'Rest of the world', ['US', 'FR', 'KR', 'TW', 'GB', 'DE', 'SG', 'AU', 'CA'], ['intl'], 29, 6.3, '#eef1fb', '#3d55b8']],
    dar: [['ae', 'United Arab Emirates', ['AE'], ['std'], 68, 1, '#eef1fb', '#3d55b8'], ['gcc', 'Gulf countries', ['SA', 'QA', 'KW', 'BH', 'OM'], ['gcc'], 32, 3, '#fdf3dc', '#8a5a00']]
  };
  // Postage in 30 days, in the money of the store: what buyers paid, what the couriers cost. The gap is the free delivery of the Discounts board.
  D.SHIP30 = { kiln: [4870, 6058, 198], matcha: [96000, 176400, 134], dar: [6300, 11085, 319] };
  D.BOXES = [['Mailer, padded', '26 × 18 × 4 cm', 40, 'mail'], ['Small box', '20 × 15 × 10 cm', 120, 'box'], ['Medium box', '30 × 22 × 15 cm', 210, 'box'], ['Large box, double wall', '40 × 30 × 25 cm', 420, 'box']];
  D.homeCarrier = function (sid) { return { kiln: 'USPS', matcha: 'Yamato Transport', dar: 'Aramex' }[sid]; };
  D.zonesNow = function (S, sid) { var s = D.store(sid); var zp = (S && S.zone) || {}; var rp = (S && S.rate) || {}; var added = ((S && S.newRates) || {})[sid] || [];
    return D.ZONES[sid].concat(((S && S.newZones) || {})[sid] || []).filter(function (z) { return !(zp[sid + ':' + z[0]] || {}).gone; }).map(function (z) { var p = zp[sid + ':' + z[0]] || {}; var home = z[2].length === 1 && z[2][0] === s.home;
      var base = D.SHIP[sid].filter(function (r) { return z[3].indexOf(r[0]) >= 0; }).map(function (r) { return { id: r[0], name: r[1], price: r[3], free: r[4], eta: r[5], kg: r[6], made: false }; });
      var rates = base.concat(added.filter(function (r) { return r.zone === z[0]; })).map(function (r) { var q = rp[sid + ':' + r.id] || {}; var x = Object.assign({}, r, q); x.zone = z[0]; x.carrier = x.carrier || (home ? D.homeCarrier(sid) : 'DHL Express'); x.on = !x.off; x.live = x.on && !p.off; return x; }).filter(function (r) { return !r.gone; });
      return { id: z[0], name: p.name || z[1], cc: p.cc || z[2], home: home, share: z[4], days: z[5], tile: z[6], ink: z[7], rates: rates, on: !p.off, store: sid, cur: s.cur }; }); };
  // A change to some entries of a shared map whose Undo gives back those entries only, so a later change to another entry stays.
  var shipPut = function (H, key, patches, text, o) { var all = Object.assign({}, H.now()[key] || {}); var was = {}; Object.keys(patches).forEach(function (k) { was[k] = all[k]; all[k] = Object.assign({}, all[k] || {}, patches[k]); }); var p = {}; p[key] = all; H.swap(p);
    if (text) { H.toast(text, Object.assign({ tone: 'ok' }, o || {}, { undo: function () { var a = Object.assign({}, H.now()[key] || {}); Object.keys(was).forEach(function (k) { if (was[k] === undefined) { delete a[k]; } else { a[k] = was[k]; } }); var q = {}; q[key] = a; H.swap(q); } })); } };
  D.zonePatch = function (H, sid, patches, text, o) { var p = {}; Object.keys(patches).forEach(function (id) { p[sid + ':' + id] = patches[id]; }); shipPut(H, 'zone', p, text, o); };
  D.zoneOf = function (S, sid, cc) { var zs = D.zonesNow(S, sid).filter(function (z) { return z.on; }); return zs.filter(function (z) { return z.cc.indexOf(cc) >= 0; })[0] || null; };
  // Money of a rate as the store writes it: an amount that rounds to nothing is no amount.
  D.shipAmt = function (n, cur) { var p = Math.pow(10, D.CUR[cur].dec); return Math.round((Number(n) || 0) * p) / p; };
  D.shipPrice = function (n, cur) { var a = D.shipAmt(n, cur); return a > 0 ? D.fm(a, cur) : 'Free'; };
  // Weights in the unit the store picked in Settings ("Ounces and pounds" or "Grams and kilograms"). The rates still count by the kilogram: only the words change.
  // D.wt(S, sid, grams) writes a weight; D.wt(S, sid, 0, 'each') writes the "for each kg after the first" part of a rate; D.wt(S, sid, 0, 'unit') gives 'oz' or 'g' for a form.
  D.wt = function (S, sid, g, how) { var info = (D.STOREINFO && D.STOREINFO[sid]) || {}; var unit = D.cfg ? D.cfg(S, sid, 'info', {}).unit || info.unit : info.unit; var imp = unit === 'Ounces and pounds';
    var one = function (x) { var t = x.toFixed(1); return t.replace(/\.0$/, ''); };
    var w = function (n) { n = Number(n) || 0; if (imp) { var oz = n / 28.349523125; return oz >= 16 ? one(n / 453.59237) + ' lb' : Math.max(n ? 0.1 : 0, Math.round(oz * 10) / 10) + ' oz'; } return n >= 1000 ? one(n / 1000) + ' kg' : Math.round(n) + ' g'; };
    if (how === 'unit') { return imp ? 'oz' : 'g'; }
    if (how === 'each') { return imp ? 'for each ' + w(1000) + ' after the first ' + w(1000) : 'for each kg after the first'; }
    return w(g); };
  D.rateText = function (r, cur, S, sid) { var kg = D.shipAmt(r.kg, cur); var free = D.shipAmt(r.free, cur); return D.shipPrice(r.price, cur) + (kg > 0 ? ' + ' + D.fm(kg, cur) + ' ' + D.wt(S, sid, 0, 'each') : '') + (free > 0 && D.shipAmt(r.price, cur) > 0 ? ', free from ' + D.fm(free, cur) : ''); };
  D.rateCost = function (r, subtotal, grams) { return r.free && subtotal >= r.free ? 0 : r.price + (r.kg ? r.kg * Math.max(0, Math.ceil(grams / 1000) - 1) : 0); };
  D.ratePatch = function (H, sid, id, patch, text) { var p = {}; p[sid + ':' + id] = patch; shipPut(H, 'rate', p, text); };
  // The form of one rate. Shipping and the zone board open the same one: "rate" makes a new one and asks for its zone, "rateEdit" changes one where it is.
  D.rateForm = function (H, sid, zones) { var s = D.store(sid); var sym = D.CUR[s.cur].sym.trim(); var step = D.CUR[s.cur].dec ? 0.01 : 1; var each = D.wt(H.S, sid, 0, 'each');
    var whole = function (v) { var t = String(v || ''); if (!/\d/.test(t)) { return 'Say how long, such as 3 to 5 days.'; } if (/\d[.,]\d/.test(t)) { return 'Use whole days or hours, such as 3 to 5 days.'; } return ''; };
    var money = [{ k: 'price', label: 'Price', kind: 'num', min: 0, max: 99999, step: step, unit: sym, help: '0 makes it free for everyone.' },
      { k: 'free', label: 'Free from a cart of', kind: 'num', min: 0, max: 999999, step: step, unit: sym, help: '0 means it is never free.' },
      { k: 'kg', label: 'More ' + each, kind: 'num', min: 0, max: 9999, step: step, unit: sym, span: 2, help: 'Leave 0 for one price whatever the weight.' }];
    var name = { k: 'name', label: 'Name the buyer sees', req: true, len: 40, span: 2, ph: 'Such as Standard post' }; var eta = { k: 'eta', label: 'How long it takes', req: true, len: 24, ph: '3 to 5 days', check: whole };
    var vals = function (v) { return { name: String(v.name).trim(), eta: String(v.eta).trim(), price: D.shipAmt(v.price, s.cur), free: D.shipAmt(v.free, s.cur), kg: D.shipAmt(v.kg, s.cur) }; };
    var sub = 'What a buyer in the zone picks at the checkout of ' + s.name.replace(/\.$/, '') + '.';
    H.forms.rate = { title: 'New delivery rate', sub: sub, icon: 'truck', w: 620, submit: 'Create',
      fields: [name, { k: 'zone', label: 'Zone', kind: 'select', req: true, opts: zones.map(function (z) { return [z.id, z.name + (z.on ? '' : ', paused')]; }) }, eta].concat(money),
      done: function (v) { var p = vals(v); var z = zones.filter(function (x) { return x.id === v.zone; })[0];
        var all = Object.assign({}, H.now().newRates || {}); var nid = 'n' + ((all[sid] || []).reduce(function (mx, r) { return Math.max(mx, Number(String(r.id).slice(1)) || 0); }, 0) + 1); all[sid] = (all[sid] || []).concat([Object.assign({ id: nid, zone: v.zone, made: true }, p)]);
        H.swap({ newRates: all }); H.toast(p.name + (z && !z.on ? ' is made. ' + z.name + ' is paused, so buyers see it once the zone delivers again.' : ' is offered at the checkout now.'), { tone: 'ok', undo: function () { var a = Object.assign({}, H.now().newRates || {}); a[sid] = (a[sid] || []).filter(function (r) { return r.id !== nid; }); if (!a[sid].length) { delete a[sid]; } H.swap({ newRates: a }); } }); } };
    H.forms.rateEdit = { title: 'Change the rate', sub: sub, icon: 'truck', w: 620, submit: 'Save', fields: [name, eta].concat(money),
      done: function (v, f0) { var p = vals(v); D.ratePatch(H, sid, (f0 && f0.id) || v.id, p, p.name + ' is saved. New carts get the new price.'); } };
    return function (r, zid) { if (!zones.length) { return H.say('Make a zone first: a rate belongs to a zone.', { tone: 'warn' }); }
      return r ? H.form('rateEdit', { id: r.id, name: r.name, eta: r.eta, price: r.price, free: r.free, kg: r.kg }) : H.form('rate', { name: '', zone: zid || zones[0].id, eta: '', price: 0, free: 0, kg: 0 }); }; };

  // The free delivery line a buyer at home sees: the lowest "free from" of the rates on offer in the home zone, 0 when nothing goes free. Settings, Shipping and the log name it from here.
  D.freeFrom = function (S, sid) { var cur = D.store(sid).cur; var best = 0; D.zonesNow(S, sid).forEach(function (z) { if (!z.on || !z.home) { return; } z.rates.forEach(function (r) { var f = D.shipAmt(r.free, cur); if (r.on && f > 0 && D.shipAmt(r.price, cur) > 0 && (!best || f < best)) { best = f; } }); }); return best; };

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

  // Saved views, the same on every list: the filters a person has set, kept under a name as one press.
  // Commerce gives a few ready ones; a person saves their own, for themselves or for every admin of the store.
  // Shared store: views {'store:board': [{id, name, vals, who}]}. A view holds page-state keys only, so one helper serves every list.
  // On a board: `vw: D.views(H, 'orders', { keys: {otab: 'all', how: 'all'}, cur: {otab: tab, how: how}, ready: [['Name', {otab: 'ship'}, 'what it shows']], count: function (vals) { return rows that fit; }, also: {} })` (a ready view with no row is not shown) and `<views/>` above the tabs.
  D.views = function (H, board, o) {
    var S = H.S; var sim = H.sim; var key = (sim.all ? 'all' : sim.site) + ':' + board; var def = o.keys; var cur = o.cur; var ks = Object.keys(def);
    var valOf = function (v, k) { return v[k] === undefined ? def[k] : v[k]; };
    var same = function (v) { return ks.every(function (k) { return String(valOf(v, k)) === String(cur[k] === undefined ? def[k] : cur[k]); }); };
    var mine = ((S.views || {})[key] || []);
    var all = [{ id: 'def', name: o.all || 'Everything', vals: {}, note: 'No filter.' }].concat((o.ready || []).map(function (r, i) { return { id: 'r' + i, name: r[0], vals: r[1], note: (r[2] || 'A ready view of Commerce.'), n: o.count ? o.count(r[1]) : 1 }; }).filter(function (r) { return r.n > 0; }),
      mine.map(function (m) { return { id: m.id, name: m.name, vals: m.vals, mine: true, note: m.who === 'all' ? 'Saved for every admin of this store.' : 'Saved by you, only you see it.' }; }));
    var hit = all.filter(function (v) { return same(v.vals); })[0];
    var rows = all.map(function (v) { var on = !!hit && hit.id === v.id;
      return { label: v.name, on: on, tip: v.note, bg: on ? '#eeedfb' : '#ffffff', fg: on ? '#4f4bcc' : '#3b3944', bd: on ? '#c9c6f2' : '#e4e2dc', mine: !!v.mine, delT: 'Remove the view "' + v.name + '"',
        pick: function () { var p = {}; ks.forEach(function (k) { p[k] = valOf(v.vals, k); }); H.set(Object.assign(p, o.also || {})); },
        del: function () { var nx = {}; nx[key] = mine.filter(function (x) { return x.id !== v.id; }); H.act({ views: nx }, 'The view "' + v.name + '" is removed. The rows stay as they are.', { tone: 'info' }); } }; });
    H.forms.view = { title: 'Save this view', sub: 'The filters set now become one press. It shows the rows that fit at that moment, not a copy of them.', icon: 'filter', w: 520, submit: 'Save the view', busy: 'Saving…',
      fields: [{ k: 'name', label: 'Name', req: true, len: 32, ph: 'Such as: paid by card, this week', span: 2, check: function (x) { var n = String(x).trim().toLowerCase(); return all.some(function (v) { return v.name.toLowerCase() === n; }) ? 'A view has this name already.' : ''; } },
        { k: 'who', label: 'Who sees it', kind: 'seg', val: 'me', cols: 2, span: 2, opts: [['me', 'Only me', 'A view of your own'], ['all', 'Every admin of ' + (sim.all ? 'the install' : 'this store'), 'Everyone gets it in this list']] }],
      done: function (x) { var vals = {}; ks.forEach(function (k) { if (String(cur[k]) !== String(def[k])) { vals[k] = cur[k]; } }); var n = 1; mine.forEach(function (m) { n = Math.max(n, Number(String(m.id).slice(1)) + 1); });
        var nx = {}; nx[key] = mine.concat([{ id: 'v' + n, name: String(x.name).trim(), vals: vals, who: x.who }]); H.act({ views: nx }, 'The view "' + String(x.name).trim() + '" is saved' + (x.who === 'all' ? ' for every admin.' : ', only you see it.'), {}); } };
    return { rows: rows, canSave: !hit, save: H.form('view', {}), n: mine.length };
  };

  // Made by build.py from the pages: every plugin slot that is drawn. full: a plugin already fills it on its board.
  D.SLOTLIST = [{"n": "commerce:cart:actions", "f": "Cart", "what": "a button of its own", "full": false}, {"n": "commerce:cart:side", "f": "Cart", "what": "a card of its own, such as a chat with the buyer", "full": false}, {"n": "commerce:carts:recovery", "f": "Carts", "what": "", "full": true}, {"n": "commerce:collection:side", "f": "Collection", "what": "a card of its own, such as a banner or a sale timer", "full": false}, {"n": "commerce:collections:rules", "f": "Collections", "what": "", "full": true}, {"n": "commerce:customer:actions", "f": "Customer", "what": "a button of its own", "full": false}, {"n": "commerce:customer:credit", "f": "Customer", "what": "another way to earn or spend a balance, such as loyalty points", "full": false}, {"n": "commerce:customer:timeline", "f": "Customer", "what": "its own events, such as points earned", "full": false}, {"n": "commerce:customer:side", "f": "Customer", "what": "", "full": true}, {"n": "commerce:customers:groups", "f": "Customers", "what": "a group of its own, such as members of a loyalty club", "full": false}, {"n": "commerce:developers:tools", "f": "Developers", "what": "a tool of its own, such as a console to try a request, a generator of client code or a log of the calls", "full": false}, {"n": "commerce:discount:actions", "f": "Discount", "what": "a button of its own", "full": false}, {"n": "commerce:discount:side", "f": "Discount", "what": "a card of its own, such as the gift a discount adds", "full": false}, {"n": "commerce:discounts:kinds", "f": "Discounts", "what": "", "full": true}, {"n": "commerce:emails:campaigns", "f": "Emails", "what": "newsletters and campaigns to the buyers who said yes", "full": false}, {"n": "commerce:emails:channels", "f": "Emails", "what": "another channel for the same messages, such as SMS or a chat app", "full": false}, {"n": "commerce:fields:records", "f": "Fields", "what": "a record type of its own, such as the places where a product is sold or a list of what it is made of", "full": false}, {"n": "commerce:fields:kinds", "f": "Fields", "what": "a kind of its own, such as a colour or a point on a map", "full": false}, {"n": "commerce:order:steps", "f": "Flow", "what": "a step of its own, before or after any other, such as a quality check, a hand-over to a driver or a post to an ERP", "full": false}, {"n": "commerce:order:steps", "f": "Fulfilment", "what": "a step of its own, such as a quality check", "full": false}, {"n": "commerce:fulfilment:carriers", "f": "Fulfilment", "what": "a courier or a warehouse of its own", "full": false}, {"n": "commerce:storefront:policies", "f": "Kit", "what": "a policy page of its own, such as an imprint or the rules of a subscription, or texts written for the law of one country", "full": false}, {"n": "commerce:storefront:search", "f": "Kit", "what": "a search of its own, such as one that forgives typing mistakes or learns from what buyers pick", "full": false}, {"n": "commerce:storefront:blocks", "f": "Kit", "what": "a block of its own for the page builder, such as a size guide or a bundle offer", "full": false}, {"n": "commerce:storefront:feeds", "f": "Kit", "what": "a feed format of its own, such as a shopping search, a social shop or a price comparison", "full": false}, {"n": "commerce:storefront:tags", "f": "Kit", "what": "a tag of an analytics or an advertising company, fired only after the visitor agreed", "full": false}, {"n": "commerce:languages:markets", "f": "Languages", "what": "its own prices for a market, such as a price list for one country", "full": false}, {"n": "commerce:live:boxes", "f": "Live", "what": "a box of its own on the live map, such as a point of sale, a second warehouse or a marketplace it sells on", "full": false}, {"n": "commerce:live:events", "f": "Live", "what": "its own kind of event in this stream, such as a sale at the counter or a scan in the warehouse", "full": false}, {"n": "commerce:overview:cards", "f": "Main", "what": "a card of its own for this library, such as reviews, loyalty points or ads", "full": false}, {"n": "commerce:overview:needs", "f": "Main", "what": "a line of its own", "full": false}, {"n": "commerce:mobile:customer", "f": "MobBuy", "what": "a card of its own on the buyer, such as loyalty points or a subscription", "full": false}, {"n": "commerce:mobile:discount", "f": "MobBuy", "what": "a line of its own on a discount, such as a share to a chat app", "full": false}, {"n": "commerce:mobile:product", "f": "MobCat", "what": "a card of its own under the stock, such as the supplier or a hint when to order again", "full": false}, {"n": "commerce:mobile:plugin", "f": "MobExt", "what": "a card of its own on the phone screen of the plugin, such as its newest numbers or a quick action", "full": false}, {"n": "commerce:mobile:return", "f": "MobSell", "what": "a line of its own on a return, such as a courier who collects the parcel", "full": false}, {"n": "commerce:mobile:cart", "f": "MobSell", "what": "a line of its own on a left cart, such as a message by a chat app", "full": false}, {"n": "commerce:mobile:couriers", "f": "MobSet", "what": "a courier of its own here, with its labels and its tracking", "full": false}, {"n": "commerce:mobile:providers", "f": "MobSet", "what": "a provider of its own here, as a plugin of Mishka Pay", "full": false}, {"n": "commerce:mobile:tabs", "f": "Mobile", "what": "a tab of its own here", "full": false}, {"n": "commerce:module:side", "f": "Module", "what": "a card of its own, such as its licence, its change log or a link to its support", "full": false}, {"n": "commerce:extend:cards", "f": "Modules", "what": "a card of its own, such as the licences of the paid plugins or a link to its support", "full": false}, {"n": "commerce:order:actions", "f": "Order", "what": "a button of its own", "full": false}, {"n": "commerce:order:steps", "f": "Order", "what": "a step of its own, such as picking in a warehouse", "full": false}, {"n": "commerce:order:main", "f": "Order", "what": "", "full": true}, {"n": "commerce:order:timeline", "f": "Order", "what": "its own events, like the label of the plugin Parcel labels", "full": false}, {"n": "commerce:order:documents", "f": "Order", "what": "a document of its own, such as a customs paper or a delivery note", "full": false}, {"n": "commerce:order:side", "f": "Order", "what": "", "full": true}, {"n": "commerce:order:risk", "f": "Order", "what": "the verdict of another risk service, beside the one of the provider", "full": false}, {"n": "commerce:orders:filters", "f": "Orders", "what": "a filter of its own", "full": false}, {"n": "commerce:orders:bulk_actions", "f": "Orders", "what": "", "full": true}, {"n": "commerce:orders:columns", "f": "Orders", "what": "", "full": true}, {"n": "commerce:payouts:exports", "f": "Payouts", "what": "a link to the books: an accounting plugin or an ERP connector posts each payout by itself", "full": false}, {"n": "commerce:plan:meters", "f": "Plan", "what": "a meter of its own, such as the labels it bought or the messages it sent, with its limit", "full": false}, {"n": "commerce:product:actions", "f": "Product", "what": "a button of its own", "full": false}, {"n": "commerce:product:main", "f": "Product", "what": "", "full": true}, {"n": "commerce:product:timeline", "f": "Product", "what": "its own events, such as a price watch", "full": false}, {"n": "commerce:product:side", "f": "Product", "what": "a card of its own, such as a supplier or a size chart", "full": false}, {"n": "commerce:product_edit:set", "f": "ProductEdit", "what": "another kind of set, such as one the buyer builds from a list of choices", "full": false}, {"n": "commerce:product_edit:sections", "f": "ProductEdit", "what": "", "full": true}, {"n": "commerce:product_edit:related", "f": "ProductEdit", "what": "another way to choose them, such as a recommendation service", "full": false}, {"n": "commerce:product_edit:sold_out", "f": "ProductEdit", "what": "another answer for a sold out product, such as a waiting list with a deposit", "full": false}, {"n": "commerce:product_edit:kinds", "f": "ProductEdit", "what": "", "full": true}, {"n": "commerce:products:filters", "f": "Products", "what": "a filter of its own", "full": false}, {"n": "commerce:io:sources", "f": "Products", "what": "a source or a format for Import / Export, such as a WooCommerce shop or an ERP", "full": false}, {"n": "commerce:products:grid_columns", "f": "Products", "what": "a column of its own in this grid, such as the cost, a supplier price or a field of its own", "full": false}, {"n": "commerce:products:columns", "f": "Products", "what": "", "full": true}, {"n": "commerce:provider:methods", "f": "Provider", "what": "a way to pay of its own, such as a local wallet or pay in parts", "full": false}, {"n": "commerce:provider:side", "f": "Provider", "what": "a card of its own, such as the risk rules of the provider", "full": false}, {"n": "commerce:payments:providers", "f": "Providers", "what": "a provider of its own: any plugin of Mishka Pay shows up here, with its ways to pay", "full": false}, {"n": "commerce:reports:splits", "f": "Reports", "what": "a way to split of its own", "full": false}, {"n": "commerce:reports:kinds", "f": "Reports", "what": "a report of its own", "full": false}, {"n": "commerce:return:actions", "f": "Return", "what": "a button of its own", "full": false}, {"n": "commerce:return:money", "f": "Return", "what": "another way to give the money back, such as a gift card", "full": false}, {"n": "commerce:return:side", "f": "Return", "what": "a card of its own, such as a repair instead of a refund", "full": false}, {"n": "commerce:returns:reasons", "f": "Returns", "what": "a reason of its own, or a check before a return is taken", "full": false}, {"n": "commerce:returns:ways", "f": "Returns", "what": "another way to send it back, such as a drop-off point or a courier that collects it", "full": false}, {"n": "commerce:returns:filters", "f": "Returns", "what": "a filter of its own", "full": false}, {"n": "commerce:rules:parts", "f": "Rules", "what": "a condition or an action of its own for the rules of the store", "full": false}, {"n": "commerce:segments:fields", "f": "Segments", "what": "a field to group by, such as loyalty points or a birthday", "full": false}, {"n": "commerce:settings:sections", "f": "Settings", "what": "its own settings section, shown with the others on this page", "full": false}, {"n": "commerce:shipment:actions", "f": "Shipment", "what": "a button of its own", "full": false}, {"n": "commerce:shipment:side", "f": "Shipment", "what": "a card of its own, such as proof of delivery with a photo", "full": false}, {"n": "commerce:shipping:rates", "f": "Shipping", "what": "a rate worked out by its own code, such as a live courier price or a local bike courier", "full": false}, {"n": "commerce:shipping:pickup", "f": "Shipping", "what": "pickup points of its own, such as lockers or the counter of a partner", "full": false}, {"n": "commerce:shipping:local", "f": "Shipping", "what": "its own way to bring orders, such as delivery slots or a bike courier with live tracking", "full": false}, {"n": "commerce:shipping:carriers", "f": "Shipping", "what": "a courier of its own, with labels, tracking and prices", "full": false}, {"n": "commerce:stock:filters", "f": "Stock", "what": "a filter of its own, such as a supplier", "full": false}, {"n": "commerce:stock:locations", "f": "Stock", "what": "a place of another kind, such as a warehouse with bins or a market stall", "full": false}, {"n": "commerce:store:cards", "f": "Store", "what": "a card of its own for one store, such as its visits or its uptime", "full": false}, {"n": "commerce:stores:columns", "f": "Stores", "what": "a number of its own for every store, such as visits or a review score", "full": false}, {"n": "commerce:tax:services", "f": "Tax", "what": "another tax service, or fixed rates of your own for a place the service does not know", "full": false}, {"n": "commerce:tax:buyers", "f": "Tax", "what": "another check of a tax number, such as a look in the register of a country, or its own rule for who pays no tax", "full": false}, {"n": "commerce:zone:side", "f": "Zone", "what": "a card of its own, such as duties or a local holiday calendar", "full": false}];

  return D;
}

  // ===== shared runtime: build.py pastes this into every page class =====
  // One clock and one small store are shared by all pages (sessionStorage + BroadcastChannel),
  // so a thing pressed on one page is known on the next, and live numbers agree everywhere.
  componentDidMount() {
    // The menu scrolls inside its own box, so its foot stays at screen height: bring the entry of this page into view.
    setTimeout(function () { try { var box = document.querySelector('[data-mk-navlist]'); var cur = box && box.querySelector('[aria-current="true"], [aria-current="page"]'); if (cur && cur.offsetTop + cur.offsetHeight > box.scrollTop + box.clientHeight) { box.scrollTop = cur.offsetTop - box.clientHeight / 2; } } catch (e) {} }, 60);
    var self = this;
    this._last = 0; this._vis = true; this._y = 300;
    try { this._io = new IntersectionObserver(function (es) { self._vis = es[es.length - 1].isIntersecting; }); this._io.observe(document.documentElement); } catch (e) {}
    this._act = function (e) { self._last = Date.now(); if (e && typeof e.clientY === 'number') { self._y = e.clientY; } };
    ['pointerdown', 'pointermove', 'keydown', 'wheel'].forEach(function (n) { try { window.addEventListener(n, self._act, { passive: true }); } catch (e) {} });
    // Escape closes the window on top (a question, a form, a drawer, a menu, a phone sheet) and goes no further.
    this._esc = function (e) {
      if (e.key !== 'Escape') { return; } var s = self.state || {}; var did = true;
      if (s.cf) { self.setState({ cf: null, cfText: '', cfErr: '' }); } else if (s.form) { if (self._fmClose) { self._fmClose(); } } else if (s.dr) { self.setState({ dr: null }); } else if (s.pop) { self.setState({ pop: null }); } else if (s.sheet) { self.setState({ sheet: null, sarg: null }); } else { did = false; }
      if (did) { self._escHeld = true; try { e.preventDefault(); e.stopPropagation(); if (e.stopImmediatePropagation) { e.stopImmediatePropagation(); } } catch (x) {} }
    };
    ['keydown', 'keyup'].forEach(function (n) { try { window.addEventListener(n, n === 'keydown' ? self._esc : self._escUp = function (e) { if (e.key === 'Escape' && self._escHeld) { self._escHeld = false; try { e.preventDefault(); e.stopPropagation(); } catch (x) {} } }, true); } catch (e) {} });
    this._tick = setInterval(function () {
      var h = window.innerHeight || 0;
      var fill = h > 200 && h < self.META.h - 40;
      if (self._vis && (fill || Date.now() - self._last < ('' === 'Live' ? 900000 : 45000))) /* the live view keeps moving for a quarter of an hour without a touch */ { self.setState({ t: Date.now() }); }
    }, 1000);
    try { this._bc = new BroadcastChannel('mk-store'); this._bc.onmessage = function () { self.forceUpdate(); }; } catch (e) {}
    // One download holds every board. The download of a board carries the board and what it imports, so the boards hang on one chain:
    // the Map imports the Overview and the Overview imports the rest. In a downloaded copy a link to another board shows that board in place.
    // Inside the canvas nothing is caught here: the canvas itself moves to the board.
    if (this.hubOn()) {
      this._hubGo = function (e) {
        if (e.button || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) { return; }
        var a = e.target && e.target.closest ? e.target.closest('a[href]') : null; if (!a) { return; }
        var m = /^\/?(\w+)\.dc\.html$/.exec(a.getAttribute('href') || ''); if (!m) { return; }
        var known = m[1] === '' || !!{}[m[1]];
        if (known) { e.preventDefault(); }
        if (self.hubTo(m[1])) { try { history.pushState({ mk: m[1] }, ''); } catch (x) {} try { window.scrollTo(0, 0); } catch (x2) {} }
      };
      this._hubPop = function (e) { var to = e.state && e.state.mk; if (to) { self.hubTo(to); } };
      document.addEventListener('click', this._hubGo); window.addEventListener('popstate', this._hubPop);
      if (!(this.props && this.props.start)) { try { history.replaceState({ mk: '' }, ''); } catch (x3) {} }
    }
  }
  // True when this board runs on its own, outside the canvas, and leads to other boards.
  hubOn() { try { if (!Object.keys({}).length) { return false; } if (window.__mk && !window.__mkHub) { return false; } return window.top === window.self; } catch (e) { return false; } }
  // Shows the asked board. Returns true when this board changed what it shows.
  hubTo(target) {
    var at = this.hubAt();
    if (target === '') { if (at === null) { return false; } this.setState({ at: null }); return true; }
    var via = {}[target]; if (!via) { return false; }
    if (at === via) { return false; } // the board that is shown leads there and decides for itself
    this.setState({ at: via, atName: target }); return true;
  }
  hubAt() {
    var st = this.state || {}; if (st.at !== undefined) { return st.at; }
    var start = this.hubOn() && this.props && this.props.start; return start && start !== '' && {}[start] ? {}[start] : null;
  }
  componentWillUnmount() {
    var self = this;
    clearInterval(this._tick);
    try { if (this._hubGo) { document.removeEventListener('click', this._hubGo); window.removeEventListener('popstate', this._hubPop); } } catch (e) {}
    try { window.removeEventListener('keydown', this._esc, true); window.removeEventListener('keyup', this._escUp, true); } catch (e) {}
    ['pointerdown', 'pointermove', 'keydown', 'wheel'].forEach(function (n) { try { window.removeEventListener(n, self._act); } catch (e) {} });
    try { if (this._io) { this._io.disconnect(); } if (this._bc) { this._bc.close(); } } catch (e) {}
  }
  raw() {
    try { var raw = sessionStorage.getItem('mk-store-1'); if (raw) { return JSON.parse(raw); } } catch (e) {}
    return this._mem || {};
  }
  // The store a page reads. A few switches belong to one store each (a store is one site): a page reads and writes them under their plain
  // name, and they are kept as `name@store`. In All stores a page reads those of the first store and does not change them.
  scope(r) { return r.site && r.site !== 'all' ? r.site : 'kiln'; }
  store() {
    var r = this.raw(); var sc = this.scope(r); var o = Object.assign({}, r);
    ['cartRules', 'shipRules', 'retRules', 'cRemind'].forEach(function (k) { var v = r[k + '@' + sc]; if (v !== undefined) { o[k] = v; } });
    return o;
  }
  // An undo that takes back one change and leaves newer changes alone. It is made right after the change: it keeps the leaves that differ between
  // `was` and the store now, and later puts back only those. An entry the change added to a list is taken out of the list as it is then; one it took out is put back.
  undoOf(was, keys) {
    var self = this; var SKIP = { sel: 1, hint: 1, selAt: 1, moves: 1 }; was = was || {};
    var isObj = function (v) { return !!v && typeof v === 'object' && !Array.isArray(v); };
    var js = function (v) { return JSON.stringify(v); };
    var after = this.store(); var ch = [];
    var walk = function (a, b, path) {
      if ((isObj(a) || a === undefined) && isObj(b)) { Object.keys(Object.assign({}, a || {}, b)).forEach(function (k) { walk((a || {})[k], b[k], path.concat([k])); }); return; }
      if (js(a) !== js(b)) { ch.push([path, a, b]); } };
    Object.keys(Object.assign({}, was, after)).forEach(function (k) { if (SKIP[k] || (keys && keys.indexOf(k) < 0)) { return; } walk(was[k], after[k], [k]); });
    return function () {
      var cur = self.store(); var patch = {};
      ch.forEach(function (c) { var path = c[0]; var a = c[1]; var b = c[2]; var chain = [cur]; var o = cur;
        for (var i = 0; i < path.length - 1; i++) { if (!isObj(o[path[i]])) { o[path[i]] = {}; } o = o[path[i]]; chain.push(o); }
        var k = path[path.length - 1]; var now = o[k]; var val = a;
        if ((Array.isArray(a) || a === undefined) && (Array.isArray(b) || b === undefined) && Array.isArray(now)) {
          var A = (a || []).map(js); var B = (b || []).map(js); var added = B.filter(function (x) { return A.indexOf(x) < 0; }); var N = now.map(js);
          val = now.filter(function (x, j) { return added.indexOf(N[j]) < 0; });
          (a || []).forEach(function (x, j) { if (B.indexOf(A[j]) < 0 && N.indexOf(A[j]) < 0) { val.splice(Math.min(j, val.length), 0, x); } });
          if (a === undefined && !val.length) { val = undefined; } }
        if (val === undefined) { delete o[k]; } else { o[k] = val; }
        for (var d = chain.length - 1; d > 0; d--) { if (!Object.keys(chain[d]).length) { delete chain[d - 1][path[d - 1]]; } else { break; } } // an object left empty goes too
        patch[path[0]] = cur[path[0]];
      });
      self.put(patch, true);
    };
  }
  // put merges one level into a key that holds an object; with whole = true the key is replaced, which an undo needs to take entries away again.
  put(patch, whole) {
    var s = this.raw(); var o = {}; var sc = this.scope(s);
    Object.keys(s).forEach(function (k) { o[k] = s[k]; });
    Object.keys(patch).forEach(function (k0) {
      var v = patch[k0]; var k = ['cartRules', 'shipRules', 'retRules', 'cRemind'].indexOf(k0) >= 0 ? k0 + '@' + sc : k0; if (k !== k0 && o[k] === undefined && o[k0] !== undefined) { o[k] = o[k0]; }
      if (!whole && v && typeof v === 'object' && !Array.isArray(v) && o[k] && typeof o[k] === 'object' && !Array.isArray(o[k])) { o[k] = Object.assign({}, o[k], v); } else { o[k] = v; }
    });
    this._mem = o;
    try { sessionStorage.setItem('mk-store-1', JSON.stringify(o)); } catch (e) {}
    try { if (this._bc) { this._bc.postMessage(1); } } catch (e) {}
    this.forceUpdate();
  }
  toast(text, opts) {
    var self = this; opts = opts || {};
    var id = (this._tid = (this._tid || 0) + 1);
    var list = ((this.state || {}).toasts || []).concat([{ id: id, text: text, tone: opts.tone || 'ok', undo: opts.undo || null, undoText: opts.undoText || 'Undo', href: opts.href || '', go: opts.go || null, linkText: opts.linkText || '' }]).slice(-4);
    this.setState({ toasts: list });
    setTimeout(function () { self.setState({ toasts: ((self.state || {}).toasts || []).filter(function (x) { return x.id !== id; }) }); }, opts.ms || (opts.undo ? 8000 : 5000));
  }
  nav(page, D, sim) {
    var self = this; var S = this.store(); var P = this.icons();
    var out = function (label) { return function () { self.toast(label + ' is a page of the CMS admin, outside Commerce.', { tone: 'info' }); }; };
    var link = function (label, icon) { return { link: true, label: label, icon: P[icon], go: out(label) }; };
    var G = S.groups || {};
    var isOpen = function (label) { return G[label] === undefined ? label !== 'Runtime' : !!G[label]; };
    var group = function (label, n) { var open = isOpen(label);
      return { group: true, label: label, n: n, open: open, folded: !open, rot: open ? '0deg' : '-90deg', toggle: function () { var o = {}; o[label] = !open; self.put({ groups: o }); } }; };
    var items = [link('Home', 'home')];
    var sect = function (label, rows) { items.push(group(label, rows.length)); if (isOpen(label)) { items = items.concat(rows); } };
    sect('Runtime', [link('Sites', 'pin'), link('Components', 'bolt'), link('Layouts', 'layout'), link('Error Pages', 'warn'), link('Pages', 'doc'), link('Media', 'photo'), link('Stylesheets', 'brush'), link('JS Hooks', 'code'), link('Translations', 'lang'), link('Redirects', 'link')]);
    sect('Account', [link('Users', 'user'), link('Permissions', 'shield')]);
    var closed = !!S.navClosed; var role = S.role === 'admin' ? 'admin' : 'master';
    var BUILT = ["Cart", "Carts", "Collection", "Collections", "Customer", "Customers", "Developers", "Discount", "Discounts", "Emails", "Fields", "Flow", "Fulfilment", "Kit", "Languages", "Live", "Main", "Map", "MobBuy", "MobCat", "MobExt", "MobSell", "MobSet", "Mobile", "Module", "Modules", "Order", "Orders", "Payouts", "Plan", "Product", "ProductEdit", "Products", "Provider", "Providers", "Reports", "Return", "Returns", "Rules", "Segments", "Settings", "Shipment", "Shipping", "Stock", "Store", "Stores", "Tax", "Zone"]; var isBuilt = function (f) { return BUILT.indexOf(f) >= 0; };
    var later = function (label, step) { return function () { self.toast(label + ' comes in step ' + step + '. Its page is not ready yet.', { tone: 'info' }); }; };
    var auto = [{ parent: true, label: 'Commerce', icon: P.cart, open: !closed, rot: closed ? '-90deg' : '0deg', toggle: function () { self.put({ navClosed: !closed }); } }];
    if (!closed) {
      var N = S.nav || {};
      [["overview", "Overview", "Main", "", false, [["live", "Live view", "Live", 1, false], ["reports", "Reports", "Reports", 1, false]], 1], ["orders", "Orders", "Orders", "toShip", true, [["fulfil", "Fulfilment", "Fulfilment", 3, false], ["returns", "Returns", "Returns", 3, false], ["carts", "Abandoned carts", "Carts", 3, false]], 1], ["products", "Products", "Products", "products", false, [["collections", "Collections", "Collections", 2, false], ["stock", "Stock", "Stock", 2, false]], 2], ["customers", "Customers", "Customers", "", false, [["segments", "Segments", "Segments", 5, false]], 3], ["discounts", "Discounts", "Discounts", "", false, [], 3], ["shipping", "Shipping", "Shipping", "", false, [], 4], ["payments", "Payments", "Providers", "", false, [["tax", "Tax", "Tax", 4, false], ["payouts", "Payouts", "Payouts", 4, false]], 4], ["storefront", "Storefront", "Kit", "", false, [["languages", "Languages and currencies", "Languages", 4, false], ["emails", "Emails", "Emails", 4, false]], 4], ["extend", "Extend", "Modules", "", false, [["flow", "Order flow", "Flow", 5, false], ["rules", "Rules", "Rules", 5, false], ["fields", "Custom fields", "Fields", 5, false], ["developers", "Developers", "Developers", 5, false]], 5], ["settings", "Settings", "Settings", "", false, [["stores", "Stores", "Stores", 6, true], ["plan", "Plan and usage", "Plan", 6, false]], 4]].forEach(function (m) {
        var key = m[0]; var kids = (m[5] || []).filter(function (k) { return !(k[4] && role !== 'master'); }); var on = key === page;
        var inside = kids.some(function (k) { return k[0] === page; });
        var open = N[key] === undefined ? (on || inside) : !!N[key];
        var count = m[3] ? String(sim.menu[m[3]] || '') : '';
        var hot = !!m[4] && count !== '' && count !== '0'; var built = isBuilt(m[2]);
        auto.push({ child: true, built: built, soon: !built, step: 'step ' + m[6], go: later(m[1], m[6]), label: m[1], href: m[2] + '.dc.html', cur: m[2] + '.dc.html' === self.META.file, fg: on ? '#4f4bcc' : (inside ? '#17161a' : '#5c5a54'), bg: on ? '#f2f1fc' : 'transparent', fw: on ? 800 : (inside ? 700 : 600), rail: on || inside ? '#5b57d6' : '#e6e4de',
          hasCount: built && !!count && count !== '0', count: count, cBg: hot ? '#fdf3dc' : '#eceae4', cFg: hot ? '#8a5a00' : '#3a382f',
          hasKids: kids.length > 0, kRot: open ? '0deg' : '-90deg', kOpen: open, kToggle: function () { var o = {}; o[key] = !open; self.put({ nav: o }); } });
        if (open) { kids.forEach(function (k) { var kon = k[0] === page; var kb = isBuilt(k[2]);
          auto.push({ sub: true, built: kb, soon: !kb, step: 'step ' + k[3], go: later(k[1], k[3]), label: k[1], href: k[2] + '.dc.html', cur: k[2] + '.dc.html' === self.META.file, fg: kon ? '#4f4bcc' : '#6f6d68', bg: kon ? '#f2f1fc' : 'transparent', fw: kon ? 800 : 600, dot: kon ? '#5b57d6' : '#cfcdc6' }); }); }
      });
    }
    sect('Plugins', [link('Blog', 'book'), link('Documents', 'docs'), link('Migration', 'swap'), link('Automation', 'flow'), link('File seller', 'download')].concat(auto));
    return { nav: items, navSettings: out('Settings of the CMS') };
  }
  site(sim) {
    var self = this; var st = this.state || {}; var S0 = this.store();
    var master = S0.role !== 'admin'; var cur = sim.site; var S = sim.siteRows;
    var name = S.filter(function (s) { return s[0] === cur; })[0][1];
    var pick = function (id, label) { return function () { self.put({ site: id }); self.setState({ pop: null }); self.toast(id === 'all' ? 'Master view: all 3 stores. Lists gain a Store column and money is shown in USD.' : 'Now showing ' + String(label).replace(/\.$/, '') + '.', { tone: 'info' }); }; };
    var bar = function (key, now, items) { return items.map(function (it) { var on = it[0] === now;
      return { label: it[1], on: on, bg: on ? '#ffffff' : 'transparent', fg: on ? '#17161a' : '#c9c7d1', pick: function () { var o = {}; o[key] = it[0]; if (key === 'role' && it[0] === 'admin') { o.site = 'kiln'; } self.put(o); self.setState({ pop: null }); self.toast(it[2], { tone: 'info' }); } }; }); };
    var slots = S0.slots === 'on';
    return { siteName: name, siteIsAll: cur === 'all', siteKey: cur, siteAllText: 'All 3 stores: ' + S[0][3] + ' orders. Lists gain a Store column and money is shown in USD at today\'s rate. To change something, open its store.',
      siteChips: S.slice(1).map(function (s) { return { name: s[1], n: s[3], pick: pick(s[0], s[1]) }; }),
      siteOpen: st.pop === 'site', siteToggle: function () { self.setState({ pop: st.pop === 'site' ? null : 'site' }); },
      sites: S.map(function (s) { var on = s[0] === cur; return { name: s[1], sub: s[2], n: s[3], bg: on ? '#f2f1fc' : 'transparent', dot: on ? '#5b57d6' : '#cfcdc6', pick: pick(s[0], s[1]) }; }),
      isMaster: master, isAdmin: !master, meMail: master ? 'master@example.com' : 'ana@kilnandco.example', meI: master ? 'M' : 'A',
      isCloud: sim.cloud, isSelf: !sim.cloud, slotOn: slots, slotOl: slots ? '1.5px dashed #8b87ea' : 'none',
      dvMode: bar('mode', sim.cloud ? 'cloud' : 'self', [['self', 'Self-hosted', 'Self-hosted: your own server, no plan limits and no platform fee.'], ['cloud', 'Mishka Cloud', 'Mishka Cloud: every board also shows the plan, its limits and the platform fee.']]),
      dvRole: bar('role', master ? 'master' : 'admin', [['master', 'Master', 'Master: sees every store of this install and can pick one or all of them.'], ['admin', 'Store admin', 'Store admin of Kiln & Co.: sees only that store and has no store switcher.']]),
      dvSlots: bar('slots', slots ? 'on' : 'off', [['off', 'Hidden', 'Plugin slots are hidden. This is what an admin sees.'], ['on', 'Shown', 'Plugin slots are outlined. Each one is a mishka_installer event a plugin can answer.']]) };
  }
  header(H, D, sim) {
    var self = this; var st = this.state || {}; var fz = this.store().frozen || 0; /* paused: kept in the shared store, so every board stands still together */ var q = st.hq || ''; var P = this.icons();
    var res = q.length > 0 ? D.search(q, sim) : [];
    var bellOpenN = D.bell(sim).filter(function (b) { return !b.none; }).length;
    var bell = D.bell(sim).map(function (b) { return { t: b.t, n: b.n, time: b.time, dot: b.dot, href: b.file + '.dc.html', go: function () { if (b.sel) { self.put({ sel: b.sel, hint: { v: b.hint || {} }, selAt: Date.now() }); } self.setState({ pop: null }); } }; });
    return {
      hq: q, qSet: function (e) { self.setState({ hq: e.target.value, pop: e.target.value ? 'search' : null }); },
      qOpen: st.pop === 'search' && q.length > 0, qEmpty: q.length > 0 && !res.length, qText: '"' + q + '"',
      qRes: res.map(function (r) { return { kind: r.kind, name: r.name, sub: r.sub, href: r.file + '.dc.html', icon: P[r.icon] || P.flow, go: function () { if (r.sel) { self.put({ sel: r.sel, hint: { v: r.hint || {} }, selAt: Date.now() }); } self.setState({ hq: '', pop: null }); } }; }),
      bellOpen: st.pop === 'bell', bellToggle: function () { self.setState({ pop: st.pop === 'bell' ? null : 'bell' }); }, bell: bell, bellN: String(bellOpenN), bellHot: bellOpenN > 0,
      meOpen: st.pop === 'me', meToggle: function () { self.setState({ pop: st.pop === 'me' ? null : 'me' }); },
      meProfile: function () { self.setState({ pop: null }); self.toast('Your profile is a page of the CMS admin, outside Commerce.', { tone: 'info' }); },
      meReset: function () { try { sessionStorage.removeItem('mk-store-1'); } catch (e) {} self._mem = {}; self.setState({ pop: null }); self.toast('The sample data is back to its first state.', { tone: 'info' }); try { if (self._bc) { self._bc.postMessage(1); } } catch (e) {} },
      meOut: function () { self.setState({ pop: null }); self.toast('Signing out is done by the CMS admin, outside Commerce.', { tone: 'info' }); },
      popAny: !!st.pop, popClose: function () { self.setState({ pop: null }); },
      theme: function () { self.toast('Dark mode follows the theme tokens of the CMS admin. Commerce uses them as they are.', { tone: 'info' }); },
      liveOn: !fz, livePaused: !!fz, liveText: fz ? 'Paused' : 'Live', liveWait: fz ? (function (nw) { return nw === 1 ? '1 change waits' : nw + ' changes wait'; })(Math.max(1, Math.floor((Date.now() - fz) / 3000))) : '', liveDot: fz ? '#e0a23a' : '#1f9d6b', liveAnim: fz ? 'none' : 'mk-pulse 2s infinite',
      liveToggle: function () { var now = Date.now(); if (fz) { var s = self.store(); self.put({ t0: (s.t0 || now) + (now - fz), frozen: 0 }); self.setState({ t: now }); self.toast('Live again. The page caught up.', { tone: 'ok' }); } else { self.put({ frozen: now }); self.setState({ t: now }); } }
    };
  }
  formVals(H) {
    var self = this; var st = this.state || {}; var f = st.form; var P = this.icons(); this._forms = H.forms; // kept for check.mjs, which audits every form
    if (!f || !H.forms[f.id]) { this._fmClose = null; return { open: false, fields: [], tabs: [], hasTabs: false }; }
    var def = H.forms[f.id]; var fv = st.fv || {}; var fe = st.fe || {}; var tab = st.ftab || 0; var busy = !!st.fbusy;
    var all = def.fields || [];
    var passes = function (x, vals) { if (!x.when) { return true; } var one = function (w) { var v = vals[w.k]; return w.is !== undefined ? v === w.is : (w.not !== undefined ? v !== w.not : (w.in || []).indexOf(v) >= 0); }; return Array.isArray(x.when) ? x.when.every(one) : one(x.when); }; // when: one condition or a list that must all hold
    var tabs = (def.tabs || []).map(function (t, i) { var on = i === tab; var bad = all.some(function (x) { return (x.tab || 0) === i && fe[x.k]; });
      return { label: t, fg: on ? '#17161a' : '#6f6d68', line: on ? '#5b57d6' : 'transparent', fw: on ? 800 : 600, bad: bad, pick: function () { self.setState({ ftab: i }); } }; });
    var set = function (k, v) { var o = Object.assign({}, (self.state || {}).fv || {}); o[k] = v; var e = Object.assign({}, (self.state || {}).fe || {}); delete e[k]; self.setState({ fv: o, fe: e }); };
    var LEVELS = [[1, 'Level 1', 'Asks every time'], [2, 'Level 2', 'Asks before outside actions'], [3, 'Level 3', 'Asks only when unsure'], [4, 'Level 4', 'Runs alone, reports after']];
    var fields = all.filter(function (x) { return (!(def.tabs || []).length || (x.tab || 0) === tab) && passes(x, fv); }).map(function (x) {
      var kind = x.kind || 'text'; var v = fv[x.k]; var err = fe[x.k] || '';
      var short = ['text', 'num', 'select', 'secret'].indexOf(kind) >= 0;
      var o = { label: x.label || '', help: x.help || '', hasHelp: !!x.help, req: !!x.req, err: err, hasErr: !!err, errShow: err ? 'block' : 'none', col: 'span ' + (x.span || (short ? 1 : 2)), ph: x.ph || '', unit: x.unit || '', hasUnit: !!x.unit, bd: err ? '#d98a9a' : '#e2e0d9',
        value: v === undefined || v === null ? '' : v, text: x.text || (x.kind === 'info' ? x.label : '') || '', rows: x.rows || 3,
        isTitle: kind === 'title', isField: kind !== 'title', isText: kind === 'text', isNum: kind === 'num', isArea: kind === 'area', isCode: kind === 'code', isSelect: kind === 'select', isSeg: kind === 'seg', isCards: kind === 'cards', isMulti: kind === 'multi', isToggle: kind === 'toggle', isSecret: kind === 'secret', isLevel: kind === 'level', isInfo: kind === 'info', isKv: kind === 'kv',
        hasLabel: !!x.label && ['title', 'toggle', 'info'].indexOf(kind) < 0,
        set: function (e) { set(x.k, e.target.value); } };
      if (kind === 'select') { o.opts = (x.opts || []).map(function (p) { return typeof p === 'string' ? { v: p, label: p } : { v: p[0], label: p[1] }; }); }
      if (kind === 'seg' || kind === 'cards' || kind === 'level') {
        var src = kind === 'level' ? LEVELS : (x.opts || []);
        o.grid = 'repeat(' + (x.cols || (kind === 'level' ? 4 : Math.min(src.length, 3))) + ', minmax(0, 1fr))';
        o.opts = src.map(function (p) { var id = typeof p === 'string' ? p : p[0]; var on = v === id; var locked = kind === 'level' && x.max && id > x.max;
          return { label: typeof p === 'string' ? p : p[1], note: locked ? 'Needs evidence first' : (p[2] || ''), hasNote: !!(p[2] || locked), icon: P[p[3]] || '', hasIcon: !!p[3], bd: on ? '#5b57d6' : '#e2e0d9', bg: on ? '#faf9ff' : (locked ? '#f7f6f3' : '#ffffff'), fg: locked ? '#a8a5a0' : '#17161a', ring: on ? '5px solid #5b57d6' : '2px solid #cfcdc6', sBg: on ? '#ffffff' : 'transparent', sFg: on ? '#17161a' : '#5c5a54', sSh: on ? '0 1px 2px rgba(30,28,24,0.08)' : 'none',
            pick: function () { if (locked) { self.toast('This choice is locked.', { tone: 'info' }); return; } set(x.k, id); } }; });
      }
      if (kind === 'multi') { var arr = Array.isArray(v) ? v : [];
        o.opts = (x.opts || []).map(function (p) { var id = typeof p === 'string' ? p : p[0]; var on = arr.indexOf(id) >= 0;
          return { label: typeof p === 'string' ? p : p[1], bd: on ? '#5b57d6' : '#e2e0d9', bg: on ? '#f2f1fc' : '#ffffff', fg: on ? '#4f4bcc' : '#3a382f', mark: on ? '✓ ' : '', pick: function () { set(x.k, on ? arr.filter(function (z) { return z !== id; }) : arr.concat([id])); } }; }); }
      if (kind === 'toggle') { o.on = !!v; o.knob = v ? '18px' : '2px'; o.track = v ? '#5b57d6' : '#d6d3cb'; o.note = x.note || ''; o.flip = function () { set(x.k, !v); }; }
      if (kind === 'kv') { var rows = Array.isArray(v) ? v : [];
        o.phA = x.phA || 'name'; o.phB = x.phB || 'value';
        o.pairs = rows.map(function (r, i) { var edit = function (j) { return function (e) { var n = rows.map(function (z) { return z.slice(); }); n[i][j] = e.target.value; set(x.k, n); }; };
          return { a: r[0], b: r[1], setA: edit(0), setB: edit(1), del: function () { set(x.k, rows.filter(function (z, j) { return j !== i; })); } }; });
        o.add = function () { set(x.k, rows.concat([['', '']])); }; o.addText = x.addText || 'Add a row'; }
      if (kind === 'info') { o.iBg = x.tone === 'warn' ? '#fdf8ea' : '#f7f6f3'; o.iBd = x.tone === 'warn' ? '#f3e3b8' : '#ecebe6'; o.iFg = x.tone === 'warn' ? '#6b4a00' : '#5c5a54'; }
      return o;
    });
    var lim = function (x, n) { var p = String(n).split('.'); var s = p[0].replace(/\B(?=(\d{3})+(?!\d))/g, ',') + (p[1] ? '.' + p[1] : ''); return !x.unit ? s : (x.unit === '%' ? s + '%' : (/^[a-z][a-z ]*$/.test(x.unit) ? s + ' ' + x.unit : x.unit + (x.unit.length > 1 ? ' ' : '') + s)); }; // 1%, 5 days, $80, AED 80
    var submit = function () {
      var vals = Object.assign({}, (self.state || {}).fv || {}); var errs = {};
      // Text reaches the checks and done trimmed, so a value of spaces only counts as empty.
      all.forEach(function (x) { var k0 = x.kind || 'text'; if ((k0 === 'text' || k0 === 'area' || k0 === 'secret') && typeof vals[x.k] === 'string') { vals[x.k] = vals[x.k].trim(); } });
      all.forEach(function (x) {
        if (!passes(x, vals) || x.kind === 'title' || x.kind === 'info') { return; }
        var v = vals[x.k]; var empty = v === undefined || v === null || v === '' || (Array.isArray(v) && !v.length);
        if (x.req && empty) { errs[x.k] = x.reqText || 'This is needed.'; return; }
        if (empty) { if (x.check && x.checkEmpty) { var m0 = x.check(v, vals); if (m0) { errs[x.k] = m0; } } return; } // checkEmpty: the check decides whether an empty value is fine
        if (x.len && String(v).length > x.len) { errs[x.k] = 'At most ' + x.len + ' characters.'; }
        if (x.kind === 'num') { var n = Number(v); if (isNaN(n)) { errs[x.k] = 'A number is needed.'; } else if (x.min !== undefined && n < x.min) { errs[x.k] = 'At least ' + lim(x, x.min) + '.'; } else if (x.max !== undefined && n > x.max) { errs[x.k] = 'At most ' + lim(x, x.max) + '.'; }
          // step: 1 asks for a whole number, 0.01 (the default) for at most two decimals
          else { var dec = x.step >= 1 ? 0 : (String(x.step || 0.01).split('.')[1] || '').length; var pw = Math.pow(10, dec); if (Math.abs(n * pw - Math.round(n * pw)) > 1e-6) { errs[x.k] = dec ? 'At most ' + dec + ' decimals.' : 'A whole number is needed.'; } } }
        if (x.check) { var m = x.check(v, vals); if (m) { errs[x.k] = m; } }
      });
      var bad = all.filter(function (x) { return errs[x.k]; });
      if (bad.length) { self.setState({ fe: errs, ftab: bad[0].tab || 0 }); return; }
      self.setState({ fbusy: true });
      setTimeout(function () { self.setState({ form: null, fbusy: false, fv: {}, fe: {}, ftab: 0 }); if (def.done) { def.done(vals, f.init || {}); } }, 700);
    };
    var nErr = Object.keys(fe).length;
    var last = !(def.tabs || []).length || tab === def.tabs.length - 1;
    return { open: true, title: def.title, sub: def.sub || '', icon: P[def.icon || 'edit'], w: (def.w || 760) + 'px', tabs: tabs, hasTabs: tabs.length > 0, fields: fields,
      note: def.note || '', hasNote: !!def.note, submit: submit, submitText: busy ? (def.busy || 'Saving…') : def.submit || 'Save', busy: busy, idle: !busy, btnOp: busy ? '0.7' : '1',
      hasErr: nErr > 0, errShow: nErr > 0 ? 'block' : 'none', errText: nErr === 1 ? 'One field needs a look.' : nErr + ' fields need a look.',
      hasNext: !last, next: function () { self.setState({ ftab: tab + 1 }); }, hasBack: (def.tabs || []).length > 0 && tab > 0, back: function () { self.setState({ ftab: tab - 1 }); },
      close: function () { if (busy) { return; } var shut = function () { self.setState({ form: null, fv: {}, fe: {}, ftab: 0 }); };
        if (st.fv0 !== undefined && JSON.stringify(fv) !== st.fv0) { self.setState({ cf: { title: 'Discard your changes?', text: 'What you changed in "' + def.title + '" is not saved yet.', ok: 'Discard', cancelText: 'Keep editing', tone: 'danger', then: shut }, cfText: '', cfErr: '' }); } else { shut(); } } };
  }
  drawerVals(H) {
    var self = this; var st = this.state || {}; var d = st.dr; var P = this.icons();
    if (!d) { return { open: false, sections: [], actions: [], chips: [] }; }
    var TONE = { ok: ['#edf7f1', '#177a53', '#1f9d6b'], warn: ['#fdf3dc', '#8a5a00', '#e0a23a'], bad: ['#fbeef1', '#a23a52', '#c8546d'], info: ['#f2f1fc', '#4f4bcc', '#6d69e6'], mute: ['#f2f1ec', '#5c5a54', '#a8a5a0'] };
    var close = function () { self.setState({ dr: null }); };
    var sections = (d.sections || []).map(function (s) {
      var o = { t: s.t || '', hasT: !!s.t, isRows: !!s.rows, isText: !!s.text, isCode: !!s.code, isList: !!s.list, isBars: !!s.bars, isChips: !!s.chips, isTable: !!s.table, isNote: !!s.note };
      if (s.rows) { o.rows = s.rows.map(function (r) { return { k: r[0], v: r[1], ff: r[2] === 'mono' ? "'JetBrains Mono', monospace" : 'inherit' }; }); }
      if (s.text) { o.text = s.text; }
      if (s.code) { o.code = s.code; o.codeTitle = s.codeTitle || ''; o.hasCodeTitle = !!s.codeTitle; o.copy = function () { try { if (navigator.clipboard) { navigator.clipboard.writeText(s.code); } } catch (e) {} self.toast('Copied.', { tone: 'info', ms: 2000 }); }; }
      if (s.list) { o.list = s.list.map(function (r) { var t = TONE[r.tone || 'mute']; return { t: r.t, n: r.n || '', hasN: !!r.n, r: r.r || '', hasR: !!r.r, dot: t[2] }; }); }
      if (s.bars) { o.bars = s.bars.map(function (b) { return { k: b[0], v: b[1], pct: b[2] + '%', bg: b[3] || '#5b57d6' }; }); }
      if (s.chips) { o.chips = s.chips; }
      if (s.table) { o.grid = s.table.grid || 'repeat(' + s.table.cols.length + ', minmax(0, 1fr))'; o.heads = s.table.cols; o.cells = [].concat.apply([], s.table.rows); }
      if (s.note) { var n = TONE[s.tone || 'mute']; o.note = s.note; o.nBg = n[0]; o.nFg = n[1]; }
      return o;
    });
    var actions = (d.actions || []).map(function (a) { var prim = a.kind === 'primary'; var danger = a.kind === 'danger';
      return { label: a.label, isLink: !!a.file, isBtn: !a.file, href: a.file ? a.file + '.dc.html' : '', bg: prim ? 'linear-gradient(140deg,#625ee0,#4f4bcc)' : '#ffffff', fg: prim ? '#ffffff' : (danger ? '#a23a52' : '#3a382f'), bd: prim ? 'transparent' : (danger ? '#f0d5dc' : '#ecebe6'),
        run: function () { if (a.sel) { self.put({ sel: a.sel, hint: { v: a.hint || {} }, selAt: Date.now() }); } if (a.keep !== true) { close(); } if (a.do) { a.do(); } } }; });
    var tone = TONE[d.tone || 'info'];
    return { open: true, title: d.title, sub: d.sub || '', hasSub: !!d.sub, icon: P[d.icon || 'doc'], tile: tone[0], ink: tone[1], chips: (d.chips || []).map(function (c) { var t = TONE[c[1] || 'mute']; return { t: c[0], bg: t[0], fg: t[1] }; }), sections: sections, actions: actions, hasActions: actions.length > 0, close: close };
  }
  confirmVals() {
    var self = this; var st = this.state || {}; var c = st.cf;
    if (!c) { return { open: false }; }
    var danger = c.tone === 'danger';
    var close = function () { self.setState({ cf: null, cfText: '', cfErr: '' }); };
    return { open: true, title: c.title, text: c.text || '', ok: c.ok || 'Yes', okBg: danger ? '#b3445c' : 'linear-gradient(140deg,#625ee0,#4f4bcc)', hasReason: !!c.reason, reasonLabel: (c.reason || {}).label || '', reasonPh: (c.reason || {}).ph || '', reasonVal: st.cfText || '',
      setReason: function (e) { self.setState({ cfText: e.target.value, cfErr: '' }); }, err: st.cfErr || '', hasErr: !!st.cfErr, cancel: close, cancelText: c.cancelText || 'Cancel', oneLine: !!(c.reason && c.reason.must), manyLines: !!(c.reason && !c.reason.must),
      go: function () { var t = (self.state || {}).cfText || ''; if (c.reason && c.reason.must && t.trim() !== c.reason.must) { self.setState({ cfErr: 'Type "' + c.reason.must + '" exactly as it is written.' }); return; }
        if (c.reason && c.reason.req && !t.trim()) { self.setState({ cfErr: 'Please say why, in a few words.' }); return; } close(); if (c.then) { c.then(t); } } };
  }
  renderVals() {
    var self = this; var st = this.state || {}; var S = this.store();
    var RESERVED = { form: 1, fv: 1, fv0: 1, fe: 1, ftab: 1, fbusy: 1, dr: 1, cf: 1, cfText: 1, cfErr: 1, toasts: 1, hq: 1, seenAt: 1, at: 1, atName: 1 };
    if (!S.t0) { S.t0 = Date.now(); var R0 = Object.assign({}, this.raw(), { t0: S.t0 }); this._mem = R0; try { sessionStorage.setItem('mk-store-1', JSON.stringify(R0)); } catch (e) {} }
    var T = Math.max(0, Math.floor(((S.frozen || Date.now()) - S.t0) / 1000));
    var D = this._D || (this._D = this.makeData());
    var sim = D.sim(T, S);
    var G = '#1f9d6b', A = '#e0a23a', R = '#c8546d', N = '#e4e2dc', I = '#6d69e6';
    var tall = (window.innerHeight || 0) > 1300;
    var H = {
      T: T, S: S, st: st, sim: sim, G: G, A: A, R: R, N: N, I: I, P: this.icons(), forms: {},
      set: function (o) { Object.keys(o || {}).forEach(function (k) { if (RESERVED[k]) { throw new Error('a page must not use the state name "' + k + '": the shared chrome owns it'); } }); self.setState(o); },
      val: function (k, d) { return st[k] === undefined ? d : st[k]; },
      put: function (p) { self.put(p); },
      swap: function (p) { self.put(p, true); }, // replaces each key whole: use it in an undo, where put would keep the entries that were added
      // A change with an Undo that gives back exactly what was there. Use it for every change that offers Undo: act({key: value}, 'What happened.', {tone, whole, href, linkText, go}).
      act: function (patch, text, o) { o = o || {}; var was = self.store(); self.put(patch, !!o.whole);
        self.toast(text, Object.assign({ tone: 'ok' }, o, { undo: self.undoOf(was, Object.keys(patch)) })); },
      now: function () { return self.store(); },
      // An Undo for a change made by several writes: take `var was = H.now()` before the change and, AFTER the last write, `undo: H.back(was)`. It takes back this change only: newer changes stay.
      back: function (was, keys) { return self.undoOf(was, keys); },
      sel: function (k, d) { return (S.sel && S.sel[k]) || d; },
      go: function (sel, hint) { return function () { var at = Date.now(); self.setState({ seenAt: at }); self.put({ sel: sel || {}, hint: { v: hint || {} }, selAt: at }); }; },
      pick: function (stateKey, hintKey, def, fromSel) {
        var fresh = S.selAt && S.selAt !== st.seenAt;
        if (!fresh) { return st[stateKey] === undefined ? def : st[stateKey]; }
        if (!self._adopt) { self._adopt = {}; setTimeout(function () { var o = self._adopt || {}; self._adopt = null; o.seenAt = S.selAt; self.setState(o); }, 0); }
        var hv = fromSel ? (S.sel || {}) : ((S.hint && S.hint.v) || {}); var v = hv[hintKey] !== undefined && hv[hintKey] !== null ? hv[hintKey] : def;
        self._adopt[stateKey] = v; return v; },
      toast: function (t, o) { self.toast(t, o); },
      say: function (t, o) { return function () { self.toast(t, o); }; },
      form: function (id, init) { return function () { var def = H.forms[id]; if (!def) { return; } var fv = {}; (def.fields || []).forEach(function (x) { if (x.val !== undefined) { fv[x.k] = x.val; } }); Object.assign(fv, init || {}); self.setState({ form: { id: id, init: init || {} }, fv: fv, fv0: JSON.stringify(fv), fe: {}, ftab: 0, fbusy: false, dr: null, pop: null }); }; },
      drawer: function (def) { return function () { self.setState({ dr: def, pop: null }); }; },
      ask: function (def) { return function () { self.setState({ cf: def, cfText: '', cfErr: '', pop: null }); }; },
      load: function (key, ms) { var o = Object.assign({}, (self.state || {}).ld || {}); o[key] = true; self.setState({ ld: o }); setTimeout(function () { var p = Object.assign({}, (self.state || {}).ld || {}); delete p[key]; self.setState({ ld: p }); }, ms || 700); },
      ld: function (key) { return !!(st.ld || {})[key]; },
      seg: function (key, items, def, onPick) { if (RESERVED[key]) { throw new Error('a page must not use the state name "' + key + '": the shared chrome owns it'); } var cur = st[key] === undefined ? def : st[key];
        return items.map(function (it) { var id = typeof it === 'string' ? it : it[0]; var on = id === cur; var n = typeof it === 'string' ? '' : (it[2] === undefined ? '' : String(it[2]));
          return { label: typeof it === 'string' ? it : it[1], n: n, hasN: n !== '', on: on, bg: on ? '#ffffff' : 'transparent', fg: on ? '#17161a' : '#5c5a54', sh: on ? '0 1px 2px rgba(30,28,24,0.08)' : 'none', line: on ? '#5b57d6' : 'transparent', fw: on ? 800 : 600, nBg: on ? '#eeedfb' : '#eceae4', nFg: on ? '#4f4bcc' : '#5c5a54',
            pick: function () { var o = {}; o[key] = id; self.setState(o); if (onPick) { onPick(id); } } }; }); },
      lv: function (n) { return [1, 2, 3, 4].map(function (i) { return i <= n ? (n === 4 ? '#17161a' : '#5b57d6') : '#e4e2dc'; }); },
      pipeX: function (done, total, cur, moving) { var o = []; for (var i = 0; i < total; i++) { var c = i === done; o.push({ bg: i < done ? G : (c ? cur : N), img: c && moving ? 'repeating-linear-gradient(45deg, rgba(255,255,255,0.38) 0, rgba(255,255,255,0.38) 5px, transparent 5px, transparent 10px)' : 'none', an: c && moving ? 'mk-stripes .8s linear infinite' : 'none' }); } return o; },
      flip: function (n) { var e = Math.floor(n) % 2 === 0; return { even: e, odd: !e }; },
      pipe: function (done, total, cur) { var o = []; for (var i = 0; i < total; i++) { o.push(i < done ? G : (i === done ? cur : N)); } return o; },
      hist: function (s) { return s.split('').map(function (c) { return c === 'g' ? G : (c === 'a' ? A : (c === 'r' ? R : N)); }); },
      av: function (name) { var C = [['#eeedfb', '#4f4bcc'], ['#e9f6ef', '#177a53'], ['#fbf0e3', '#8a5a00'], ['#eef1fb', '#3d55b8'], ['#fbeef1', '#a23a52'], ['#f2f1ec', '#5c5a54']]; var n = 0; for (var i = 0; i < name.length; i++) { n = (n * 31 + name.charCodeAt(i)) % 997; } var c = C[n % C.length]; var parts = name.split(' '); return { name: name, i: (parts[0].charAt(0) + (parts[1] ? parts[1].charAt(0) : '')).toUpperCase(), bg: c[0], fg: c[1] }; },
      money: function (n, d) { return '$' + Number(n).toFixed(d === undefined ? 2 : d).replace(/\B(?=(\d{3})+(?!\d))/g, ','); },
      num: function (n) { return String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ','); },
      ago: function (s) { s = Math.max(0, Math.round(s)); return s < 5 ? 'just now' : (s < 60 ? s + ' s ago' : (s < 3600 ? Math.floor(s / 60) + ' min ago' : Math.floor(s / 3600) + ' h ago')); },
      dur: function (s) { s = Math.max(0, Math.round(s)); return s < 60 ? s + ' s' : Math.floor(s / 60) + ' min ' + (s % 60 < 10 ? '0' : '') + (s % 60) + ' s'; },
      left: function (s) { s = Math.max(0, Math.round(s)); return s < 60 ? s + ' s' : (s < 3600 ? Math.ceil(s / 60) + ' min' : Math.floor(s / 3600) + ' h ' + Math.floor((s % 3600) / 60) + ' min'); }
    };
    if (sim.lastNew && this._seenNew !== sim.lastNew.id) { var firstSeen = this._seenNew === undefined; this._seenNew = sim.lastNew.id; if (!firstSeen) { var ln = sim.lastNew; setTimeout(function () { self.toast('New order ' + ln.no + ': ' + ln.what + ', ' + ln.total + '.', { tone: 'ok', href: 'Order.dc.html', linkText: 'Open it', go: function () { self.put({ sel: { order: ln.id }, hint: { v: {} }, selAt: Date.now() }); }, ms: 4500 }); }, 0); } }
    var pageVals = this.page(st, H, D) || {};
    this._H = H;
    var v = Object.assign({}, this.site(sim), this.nav(this.META.tab, D, sim), this.header(H, D, sim));
    v.fm = this.formVals(H); this._fmClose = v.fm.open ? v.fm.close : null; v.dr = this.drawerVals(H); v.cf = this.confirmVals(); v.evalGo = H.go({ suite: this.META.suite });
    var TT = { ok: ['#1f9d6b', '#4fd39f'], warn: ['#e0a23a', '#f0b453'], err: ['#c8546d', '#f08aa0'], info: ['#6d69e6', '#a5a1ff'] };
    v.toasts = (st.toasts || []).map(function (t) { var c = TT[t.tone] || TT.ok; return { text: t.text, dot: c[0], hasUndo: !!t.undo, undoText: t.undoText, undo: function () { self.setState({ toasts: ((self.state || {}).toasts || []).filter(function (x) { return x.id !== t.id; }) }); if (t.undo) { t.undo(); } }, hasLink: !!t.href, href: t.href, linkText: t.linkText, go: t.go || function () {}, lc: c[1] }; });
    v.hasToasts = v.toasts.length > 0;
    v.anyOverlay = v.fm.open || v.dr.open || v.cf.open;
    v.ovAlign = tall ? 'flex-start' : 'center';
    v.ovPad = tall ? Math.max(24, (this._y || 300) - 240) + 'px' : '0px';
    v.ovMaxH = tall ? '860px' : 'calc(100vh - 64px)';
    v.toastRight = v.dr.open && !v.fm.open && !v.cf.open ? '562px' : '22px'; // beside an open drawer, never on top of its buttons
    v.toastBottom = tall ? 'auto' : '22px';
    v.toastTop = tall ? Math.max(24, (this._y || 300) + 80) + 'px' : 'auto';
    // Which board shows: this one, or one it imports (only in a downloaded copy).
    var hubAt = this.hubAt(); v.self = hubAt === null; v.at = {}; if (hubAt) { v.at[hubAt] = true; }
    v.atName = hubAt === null ? '' : ((this.state || {}).atName || (this.props && this.props.start) || hubAt);
    // The chrome reads its values from "sh", so a page value with the same name can never break it.
    v.facts = JSON.stringify(pageVals.facts || {}); // the shared numbers this board shows; check.mjs compares them across boards
    var out = Object.assign({}, v, pageVals); out.sh = v;
    return out;
  }
};
