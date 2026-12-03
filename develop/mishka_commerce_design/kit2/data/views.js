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
