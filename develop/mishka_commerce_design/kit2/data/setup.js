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
