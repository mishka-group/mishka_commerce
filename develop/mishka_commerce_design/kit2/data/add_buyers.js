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
