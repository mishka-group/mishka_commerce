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
