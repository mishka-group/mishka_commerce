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
      var fill = h > 200 && h < DESIGN_H - 40;
      if (self._vis && (fill || Date.now() - self._last < (PAGE_NAME === 'Live' ? 900000 : 45000))) /* the live view keeps moving for a quarter of an hour without a touch */ { self.setState({ t: Date.now() }); }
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
        var known = m[1] === PAGE_NAME || !!HUB_VIA[m[1]];
        if (known) { e.preventDefault(); }
        if (self.hubTo(m[1])) { try { history.pushState({ mk: m[1] }, ''); } catch (x) {} try { window.scrollTo(0, 0); } catch (x2) {} }
      };
      this._hubPop = function (e) { var to = e.state && e.state.mk; if (to) { self.hubTo(to); } };
      document.addEventListener('click', this._hubGo); window.addEventListener('popstate', this._hubPop);
      if (!(this.props && this.props.start)) { try { history.replaceState({ mk: PAGE_NAME }, ''); } catch (x3) {} }
    }
  }
  // True when this board runs on its own, outside the canvas, and leads to other boards.
  hubOn() { try { if (!Object.keys(HUB_VIA).length) { return false; } if (window.__mk && !window.__mkHub) { return false; } return window.top === window.self; } catch (e) { return false; } }
  // Shows the asked board. Returns true when this board changed what it shows.
  hubTo(target) {
    var at = this.hubAt();
    if (target === PAGE_NAME) { if (at === null) { return false; } this.setState({ at: null }); return true; }
    var via = HUB_VIA[target]; if (!via) { return false; }
    if (at === via) { return false; } // the board that is shown leads there and decides for itself
    this.setState({ at: via, atName: target }); return true;
  }
  hubAt() {
    var st = this.state || {}; if (st.at !== undefined) { return st.at; }
    var start = this.hubOn() && this.props && this.props.start; return start && start !== PAGE_NAME && HUB_VIA[start] ? HUB_VIA[start] : null;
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
    try { var raw = sessionStorage.getItem(STORE_KEY); if (raw) { return JSON.parse(raw); } } catch (e) {}
    return this._mem || {};
  }
  // The store a page reads. A few switches belong to one store each (a store is one site): a page reads and writes them under their plain
  // name, and they are kept as `name@store`. In All stores a page reads those of the first store and does not change them.
  scope(r) { return r.site && r.site !== 'all' ? r.site : 'kiln'; }
  store() {
    var r = this.raw(); var sc = this.scope(r); var o = Object.assign({}, r);
    PER_STORE.forEach(function (k) { var v = r[k + '@' + sc]; if (v !== undefined) { o[k] = v; } });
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
      var v = patch[k0]; var k = PER_STORE.indexOf(k0) >= 0 ? k0 + '@' + sc : k0; if (k !== k0 && o[k] === undefined && o[k0] !== undefined) { o[k] = o[k0]; }
      if (!whole && v && typeof v === 'object' && !Array.isArray(v) && o[k] && typeof o[k] === 'object' && !Array.isArray(o[k])) { o[k] = Object.assign({}, o[k], v); } else { o[k] = v; }
    });
    this._mem = o;
    try { sessionStorage.setItem(STORE_KEY, JSON.stringify(o)); } catch (e) {}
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
    var BUILT = BUILT_PAGES; var isBuilt = function (f) { return BUILT.indexOf(f) >= 0; };
    var later = function (label, step) { return function () { self.toast(label + ' comes in step ' + step + '. Its page is not ready yet.', { tone: 'info' }); }; };
    var auto = [{ parent: true, label: 'Commerce', icon: P.cart, open: !closed, rot: closed ? '-90deg' : '0deg', toggle: function () { self.put({ navClosed: !closed }); } }];
    if (!closed) {
      var N = S.nav || {};
      MENU.forEach(function (m) {
        var key = m[0]; var kids = (m[5] || []).filter(function (k) { return !(k[4] && role !== 'master'); }); var on = key === page;
        var inside = kids.some(function (k) { return k[0] === page; });
        var open = N[key] === undefined ? (on || inside) : !!N[key];
        var count = m[3] ? String(sim.menu[m[3]] || '') : '';
        var hot = !!m[4] && count !== '' && count !== '0'; var built = isBuilt(m[2]);
        auto.push({ child: true, built: built, soon: !built, step: 'step ' + m[6], go: later(m[1], m[6]), label: m[1], href: m[2] + '.dc.html', cur: m[2] + '.dc.html' === PAGE_FILE, fg: on ? '#4f4bcc' : (inside ? '#17161a' : '#5c5a54'), bg: on ? '#f2f1fc' : 'transparent', fw: on ? 800 : (inside ? 700 : 600), rail: on || inside ? '#5b57d6' : '#e6e4de',
          hasCount: built && !!count && count !== '0', count: count, cBg: hot ? '#fdf3dc' : '#eceae4', cFg: hot ? '#8a5a00' : '#3a382f',
          hasKids: kids.length > 0, kRot: open ? '0deg' : '-90deg', kOpen: open, kToggle: function () { var o = {}; o[key] = !open; self.put({ nav: o }); } });
        if (open) { kids.forEach(function (k) { var kon = k[0] === page; var kb = isBuilt(k[2]);
          auto.push({ sub: true, built: kb, soon: !kb, step: 'step ' + k[3], go: later(k[1], k[3]), label: k[1], href: k[2] + '.dc.html', cur: k[2] + '.dc.html' === PAGE_FILE, fg: kon ? '#4f4bcc' : '#6f6d68', bg: kon ? '#f2f1fc' : 'transparent', fw: kon ? 800 : 600, dot: kon ? '#5b57d6' : '#cfcdc6' }); }); }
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
      meReset: function () { try { sessionStorage.removeItem(STORE_KEY); } catch (e) {} self._mem = {}; self.setState({ pop: null }); self.toast('The sample data is back to its first state.', { tone: 'info' }); try { if (self._bc) { self._bc.postMessage(1); } } catch (e) {} },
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
    if (!S.t0) { S.t0 = Date.now(); var R0 = Object.assign({}, this.raw(), { t0: S.t0 }); this._mem = R0; try { sessionStorage.setItem(STORE_KEY, JSON.stringify(R0)); } catch (e) {} }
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
    var v = Object.assign({}, this.site(sim), this.nav(PAGE_TAB, D, sim), this.header(H, D, sim));
    v.fm = this.formVals(H); this._fmClose = v.fm.open ? v.fm.close : null; v.dr = this.drawerVals(H); v.cf = this.confirmVals(); v.evalGo = H.go({ suite: EVAL_SUITE });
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
