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
