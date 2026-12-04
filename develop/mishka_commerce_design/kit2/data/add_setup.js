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
