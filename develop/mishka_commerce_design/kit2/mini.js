// A small stand-in for the canvas runtime, for local checks only.
// It renders a .dc.html page (holes, sc-for, sc-if, handlers), keeps DOM nodes between renders like React does,
// and moves between pages on <a href="X.dc.html"> the way Play does.
(function () {
  var PAGES = window.__PAGES__;
  var BOOL = { checked: 1, disabled: 1, selected: 1, hidden: 1, open: 1, required: 1, readonly: 1 };
  function DCLogic() { this.state = undefined; this.props = {}; }
  DCLogic.prototype.setState = function (o) { var p = typeof o === 'function' ? o(this.state || {}) : o; this.state = Object.assign({}, this.state || {}, p); if (this.__render) { this.__render(); } };
  DCLogic.prototype.forceUpdate = function () { if (this.__render) { this.__render(); } };
  window.DCLogic = DCLogic;

  function esc(s) { return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;'); }
  function parse(src) {
    var re = /<sc-for\b([^>]*)>|<\/sc-for>|<sc-if\b([^>]*)>|<\/sc-if>|<dc-import\b([^>]*)><\/dc-import>/g;
    var root = { type: 'root', children: [] }; var stack = [root]; var last = 0; var m;
    var hole = function (a, n) { var x = a.match(new RegExp('\\b' + n + '="\\{\\{\\s*([\\w.$]+)\\s*\\}\\}"')); return x ? x[1] : null; };
    var plain = function (a, n) { var x = a.match(new RegExp('\\b' + n + '="([^"]*)"')); return x ? x[1] : null; };
    while ((m = re.exec(src))) {
      if (m.index > last) { stack[stack.length - 1].children.push({ type: 'text', text: src.slice(last, m.index) }); }
      last = re.lastIndex;
      if (m[0].indexOf('<dc-import') === 0) { stack[stack.length - 1].children.push({ type: 'import', name: plain(m[3], 'name'), start: hole(m[3], 'start') }); continue; }
      if (m[0].indexOf('<sc-for') === 0) { var f = { type: 'for', list: hole(m[1], 'list'), as: plain(m[1], 'as'), children: [] }; stack[stack.length - 1].children.push(f); stack.push(f); }
      else if (m[0].indexOf('<sc-if') === 0) { var c = { type: 'if', value: hole(m[2], 'value'), children: [] }; stack[stack.length - 1].children.push(c); stack.push(c); }
      else { stack.pop(); }
    }
    if (last < src.length) { root.children.push({ type: 'text', text: src.slice(last) }); }
    if (stack.length !== 1) { throw new Error('unbalanced sc tags'); }
    return root;
  }
  function get(scope, p) {
    if (p === 'true') { return true; } if (p === 'false') { return false; }
    var keys = p.split('.'); var s = scope;
    while (s && !(keys[0] in s.vars)) { s = s.parent; }
    var v = s ? s.vars : undefined;
    for (var i = 0; i < keys.length; i++) { v = v == null ? undefined : v[keys[i]]; }
    return v;
  }
  function render(node, scope, ctx) {
    if (node.type === 'text') {
      return node.text
        .replace(/\s(on[A-Z][A-Za-z]*)="\{\{\s*([\w.$]+)\s*\}\}"/g, function (_, ev, p) { var fn = get(scope, p); if (typeof fn !== 'function') { ctx.missing.push(p); return ''; } ctx.h.push(fn); return ' data-on-' + ev.slice(2).toLowerCase() + '="' + (ctx.h.length - 1) + '"'; })
        .replace(/\s([a-z-]+)="\{\{\s*([\w.$]+)\s*\}\}"/g, function (all, attr, p) { var v = get(scope, p);
          if (BOOL[attr]) { return v ? ' ' + attr : ''; }
          if (attr === 'value') { return ' value="' + esc(v == null ? '' : v) + '" data-ctl="1"'; }
          if (v === undefined) { ctx.missing.push(p); }
          return ' ' + attr + '="' + (v == null || typeof v === 'function' ? '' : esc(v)) + '"'; })
        .replace(/\{\{\s*([\w.$]+)\s*\}\}/g, function (_, p) { var v = get(scope, p); if (v === undefined) { ctx.missing.push(p); } return v == null || typeof v === 'function' ? '' : esc(v); });
    }
    if (node.type === 'for') {
      var list = get(scope, node.list) || [];
      return list.map(function (item, i) { var vars = { $index: i }; vars[node.as] = item; return node.children.map(function (c) { return render(c, { vars: vars, parent: scope }, ctx); }).join(''); }).join('');
    }
    if (node.type === 'import') { return ctx.kid(node, scope, ctx); }
    if (node.type === 'if') { return get(scope, node.value) ? node.children.map(function (c) { return render(c, scope, ctx); }).join('') : ''; }
    return node.children.map(function (c) { return render(c, scope, ctx); }).join('');
  }
  function morph(a, b) {
    if (a.nodeType !== b.nodeType || a.nodeName !== b.nodeName || (a.nodeType === 1 && a.getAttribute('data-k') !== b.getAttribute('data-k'))) { a.replaceWith(b); return; }
    if (a.nodeType === 3) { if (a.nodeValue !== b.nodeValue) { a.nodeValue = b.nodeValue; } return; }
    if (a.nodeType !== 1) { return; }
    var i; var an = a.attributes; var bn = b.attributes;
    for (i = an.length - 1; i >= 0; i--) { if (!b.hasAttribute(an[i].name)) { a.removeAttribute(an[i].name); } }
    for (i = 0; i < bn.length; i++) { if (a.getAttribute(bn[i].name) !== bn[i].value) { a.setAttribute(bn[i].name, bn[i].value); } }
    var ac = Array.prototype.slice.call(a.childNodes); var bc = Array.prototype.slice.call(b.childNodes);
    for (i = 0; i < bc.length; i++) { if (i < ac.length) { morph(ac[i], bc[i]); } else { a.appendChild(bc[i]); } }
    for (i = bc.length; i < ac.length; i++) { ac[i].remove(); }
    if (a.hasAttribute('data-ctl')) { var v = a.getAttribute('value') || ''; if (a.value !== v) { a.value = v; } }
    if (a.tagName === 'INPUT' && (a.type === 'checkbox' || a.type === 'radio')) { a.checked = a.hasAttribute('checked'); }
  }

  window.__mkHub = /[?&]hub=1/.test(location.search); // ?hub=1: behave like a downloaded copy of one board
  var live = {}; var cur = null; var handlers = []; var root = document.getElementById('mk-root'); var head = document.getElementById('mk-head');
  window.__mk = { errors: [], missing: [], renders: 0, page: null, nav: [] };
  // A <dc-import>: the imported board is drawn inside the one that imports it, as the canvas runtime does.
  var kids = {};
  function kid(node, scope, ctx) {
    var n = node.name; var page = PAGES[n]; if (!page) { window.__mk.errors.push('import of a missing page: ' + n); return ''; }
    if (!kids[n]) {
      var C; try { C = new Function('DCLogic', page.script + '\nreturn Component;')(DCLogic); } catch (e) { window.__mk.errors.push('script ' + n + ': ' + e.message); return ''; }
      kids[n] = { inst: new C(), tree: parse(page.body), fresh: true }; kids[n].inst.__render = paint;
      var st = document.createElement('div'); st.innerHTML = page.head; head.appendChild(st);
    }
    ctx.used[n] = true; kids[n].inst.props = { start: node.start ? get(scope, node.start) : undefined };
    var vals; try { vals = kids[n].inst.renderVals(); } catch (e2) { window.__mk.errors.push('renderVals ' + n + ': ' + e2.message); console.error(e2); return ''; }
    return render(kids[n].tree, { vars: vals, parent: null }, ctx);
  }
  function paint() {
    if (!cur) { return; }
    var ctx = { h: [], missing: [], used: {}, kid: kid }; var vals;
    try { vals = cur.inst.renderVals(); } catch (e) { window.__mk.errors.push('renderVals: ' + e.message); console.error(e); return; }
    var html;
    try { html = render(cur.tree, { vars: vals, parent: null }, ctx); } catch (e2) { window.__mk.errors.push('render: ' + e2.message); return; }
    handlers = ctx.h; window.__mk.missing = ctx.missing; window.__mk.renders++;
    var box = document.createElement('div'); box.id = 'mk-root'; box.innerHTML = html;
    morph(root, box);
    // Imported boards: one that is new gets its mount call, one that is no longer drawn is let go.
    Object.keys(kids).forEach(function (n) { var k = kids[n];
      if (!ctx.used[n]) { try { if (k.inst.componentWillUnmount) { k.inst.componentWillUnmount(); } } catch (e) {} delete kids[n]; return; }
      if (k.fresh) { k.fresh = false; try { if (k.inst.componentDidMount) { k.inst.componentDidMount(); } } catch (e3) { window.__mk.errors.push('mount ' + n + ': ' + e3.message); } } });
    window.__mk.kids = Object.keys(kids);
    Array.prototype.forEach.call(root.querySelectorAll('[data-ctl]'), function (el) { var v = el.getAttribute('value') || ''; if (el.value !== v && document.activeElement !== el) { el.value = v; } if (el.tagName === 'SELECT' && el.value !== v) { el.value = v; } });
  }
  function mount(name) {
    if (!PAGES[name]) { name = 'Main' in PAGES ? 'Main' : Object.keys(PAGES)[0]; }
    var page = PAGES[name]; window.__mk.page = name; window.__mk.nav.push(name);
    if (!live[name]) {
      var C;
      try { C = new Function('DCLogic', page.script + '\nreturn Component;')(DCLogic); } catch (e) { window.__mk.errors.push('script ' + name + ': ' + e.message); return; }
      var inst = new C(); inst.props = {};
      live[name] = { inst: inst, tree: parse(page.body), fresh: true };
    }
    Object.keys(live).forEach(function (k) { live[k].inst.__render = null; });
    Object.keys(kids).forEach(function (k) { try { if (kids[k].inst.componentWillUnmount) { kids[k].inst.componentWillUnmount(); } } catch (e) {} delete kids[k]; });
    cur = live[name];
    head.innerHTML = page.head; document.title = page.title;
    root.innerHTML = '';
    cur.inst.__render = paint;
    paint();
    if (cur.fresh) { cur.fresh = false; try { if (cur.inst.componentDidMount) { cur.inst.componentDidMount(); } } catch (e3) { window.__mk.errors.push('mount: ' + e3.message); } }
    window.scrollTo(0, 0);
  }
  function fire(type, e) {
    var el = e.target;
    while (el && el !== document) {
      if (el.getAttribute) {
        var id = el.getAttribute('data-on-' + type);
        if (id !== null && handlers[+id]) { try { handlers[+id](e); } catch (err) { window.__mk.errors.push(type + ': ' + err.message); console.error(err); } if (type !== 'click') { return; } }
        if (type === 'click' && el.tagName === 'A') { var href = el.getAttribute('href') || '';
          if (/\.dc\.html$/.test(href) && window.__mkHub) { return; } // the page itself shows the board, as in a downloaded copy
          if (/\.dc\.html$/.test(href)) { e.preventDefault(); location.hash = '#' + href.replace('.dc.html', '').replace(/^\//, ''); return; }
          if (href.charAt(0) === '#') { e.preventDefault(); var t = href.length > 1 && document.getElementById(href.slice(1)); if (t) { t.scrollIntoView({ block: 'start' }); } return; }
          e.preventDefault(); return; }
        if (id !== null) { return; }
      }
      el = el.parentNode;
    }
  }
  ['click', 'keydown', 'mousedown', 'mouseup', 'mousemove', 'mouseleave', 'dragstart', 'dragover', 'drop', 'dragend', 'submit'].forEach(function (t) { document.addEventListener(t, function (e) { fire(t, e); }, t === 'mouseleave'); });
  document.addEventListener('input', function (e) { fire('change', e); fire('input', e); });
  document.addEventListener('change', function (e) { var tag = e.target.tagName; if (tag === 'SELECT' || e.target.type === 'checkbox' || e.target.type === 'radio') { fire('change', e); } });
  window.addEventListener('hashchange', function () { mount(location.hash.slice(1)); });
  window.__mk.mount = mount;
  // A board as on a first visit: its own state (tabs, picks, open rows) is gone too. The old instance is told to let go first.
  window.__mk.fresh = function (name) { var old = live[name]; if (old) { try { old.inst.__render = null; if (old.inst.componentWillUnmount) { old.inst.componentWillUnmount(); } } catch (e) {} delete live[name]; } mount(name); };
  window.__mk.state = function () { return cur && cur.inst.state; };
  window.__mk.set = function (o) { cur.inst.setState(o); };
  window.__mk.inst = function () { return cur && cur.inst; };
  mount(location.hash.slice(1) || 'Main');
})();
