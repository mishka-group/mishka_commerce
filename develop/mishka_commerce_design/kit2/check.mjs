// Deep checks on the preview (../preview/app.html). They hold what the click-throughs found, so the same kind of mistake is caught in seconds.
//   node check.mjs [Board ...] [--tag t] [--only load,undo,facts] [--cfg kiln,all] [--v]
//
//   load   every board in every store and mode: no error, no hole, clean wording, right money sign, nothing sticks out, the frame is tall enough
//   undo   every control: Cancel changes nothing, Undo gives back exactly the data that was there; every form is audited and sent once
//   After a load run the tallest height of each board is in heights.json; `python3 layout.py fit` sets every frame from it.
//   facts  a shared number (`facts: {key: n}` in the values of a page, or data-fact="key" on an element) is the same on every board, in every store
//
// Exit code 1 when something fails. WARN lines are for a person to read; they do not fail the run.
import puppeteer from '/Users/shahryar/Documents/Programming/Elixir/videos/mishka-cms-intro/node_modules/puppeteer-core/lib/puppeteer/puppeteer-core.js';
import fs from 'node:fs';
import path from 'node:path';

const KIT = path.dirname(new URL(import.meta.url).pathname);
const ROOT = path.dirname(KIT);
const args = process.argv.slice(2);
const flag = (n, d) => { const i = args.indexOf('--' + n); return i >= 0 ? args[i + 1] : d; };
const has = n => args.includes('--' + n);
const VALUED = ['tag', 'only', 'cfg'];
const plain = args.filter((a, i) => !a.startsWith('--') && !(i > 0 && VALUED.includes(args[i - 1].slice(2))));
const TAG = flag('tag', '');
const APP = 'file://' + path.join(ROOT, 'preview', TAG ? 'app-' + TAG + '.html' : 'app.html');
const ONLY = flag('only', 'load,undo,facts').split(',');
const sleep = ms => new Promise(r => setTimeout(r, ms));
const KEY = 'mk-store-1';

const CFG = { kiln: {}, matcha: { site: 'matcha' }, dar: { site: 'dar' }, all: { site: 'all' }, cloud: { mode: 'cloud' }, admin: { role: 'admin' }, slots: { slots: 'on' }, freecloud: { site: 'matcha', mode: 'cloud' },
  // every plugin that can be switched off is off in Kiln & Co.: no board may still show a part that such a plugin adds
  plugsoff: { plug: { 'kiln:reviews': false, 'kiln:gifts': false, 'kiln:warehouse': false, 'kiln:migration': false } } };
const PLUGS_OFF = ['Product reviews', 'Gift notes', 'Warehouse', 'Mishka Migration'];
const LOAD_CFG = flag('cfg', 'kiln,matcha,dar,all,cloud,admin,slots,freecloud,plugsoff').split(',');
const UNDO_CFG = flag('cfg', 'kiln,all').split(',');
const canvas = JSON.parse(fs.readFileSync(path.join(ROOT, 'project2', 'canvas.json'), 'utf8')).boards;
const names = plain.length ? plain : Object.keys(canvas).map(f => f.replace('.dc.html', '')).sort();
const unknown = names.filter(n => !canvas[n + '.dc.html']); if (unknown.length) { console.error('Not a board: ' + unknown.join(', ') + '. Give the names one by one (zsh does not split a variable).'); process.exit(2); }

// Words a person would not write. Each rule: [name, regex, boards it does not apply to].
const NOUNS = 'orders|products|items|days|zones|rates|emails|languages|pages|people|buyers|carts|parcels|returns|codes|payouts|stores|blocks|ways|currencies|countries|pieces|minutes|hours|weeks|months|variants|customers|units|times|uses|collections|discounts|refunds|payments|providers|reminders|steps|rows|boxes|files|photos|tags|reviews|visits|addresses|registrations|plugins|workflows|events|keys|lines|batches|locations|shelves|labels|slots';
const WORDS = [
  ['a value that did not resolve', /undefined|NaN|\[object |\bnull\b|\{\{|\}\}/],
  ['plural after 1', new RegExp('(?<![\\d.,:/-])1 (' + NOUNS + ')\\b')],
  ['two periods', /[^.]\.\.(?!\.)/],
  ['space before a comma or period', / [,.](\s|$)/],
  ['a dash', /[–—]/],
  ['design wording', /this design|real admin|prototype|mock-?up|\bstep \d\b/i, ['Map']],
  ['empty brackets', /\(\s*\)|""|''/],
];

const IN_PAGE = () => {
  window.__ck = {
    VOL: ['sel', 'hint', 'selAt', 't0', 'sst', 'seenAt', 'moves'], // moves is the stock ledger: an undo adds a correction line, as a ledger must
    prune(v) {
      if (Array.isArray(v)) { return v.map(x => this.prune(x)); }
      if (v && typeof v === 'object') { const o = {}; Object.keys(v).sort().forEach(k => { const p = this.prune(v[k]); const empty = p === null || p === undefined || (typeof p === 'object' && !Object.keys(p).length); if (!empty) { o[k] = p; } }); return o; }
      return v;
    },
    snap() { let s = {}; try { s = JSON.parse(sessionStorage.getItem('mk-store-1') || '{}'); } catch (e) {} this.VOL.forEach(k => delete s[k]); if (s.stk) { Object.keys(s.stk).forEach(k => { if (!s.stk[k]) delete s.stk[k]; }); } // stk holds changes: 0 is no change
      return JSON.stringify(this.prune(s)); },
    diff(a, b) { const x = JSON.parse(a); const y = JSON.parse(b); const out = []; new Set([...Object.keys(x), ...Object.keys(y)]).forEach(k => { const p = JSON.stringify(x[k]); const q = JSON.stringify(y[k]); if (p !== q) { out.push(k + ': ' + String(p).slice(0, 90) + ' -> ' + String(q).slice(0, 90)); } }); return out; },
    controls() { return [...document.querySelectorAll('main [data-on-click]')].filter(e => !e.closest('[role="dialog"], [role="alertdialog"]')); },
    label(el) { return (el.getAttribute('aria-label') || el.getAttribute('title') || el.textContent || '').replace(/\s+/g, ' ').trim().slice(0, 60) || el.tagName; },
    sig(el) { return el.tagName + '|' + (el.getAttribute('style') || '').replace(/#[0-9a-f]{3,8}|rgba?\([^)]*\)|[\d.]+(px|%|fr)?/gi, '').slice(0, 160) + '|' + this.label(el).replace(/[\d.,]+/g, '#').replace(/\b[A-Z][\w&'.-]*\b/g, 'N').slice(0, 30); },
    overlay() { const st = window.__mk.state() || {}; return { cf: !!st.cf, form: st.form ? st.form.id : '', dr: !!st.dr, undo: document.querySelectorAll('[data-mk="undo"]').length, toasts: [...document.querySelectorAll('[role="alert"]')].map(e => e.textContent.replace(/\s+/g, ' ').trim()).filter(Boolean) }; },
    text() { return [...document.querySelectorAll('[role="dialog"], [role="alertdialog"], [role="alert"]')].map(e => e.innerText).join('\n'); },
  };
};

async function open(browser, board, store) {
  const tab = await browser.newPage();
  await tab.setViewport({ width: 1440, height: 900 });
  const errs = [];
  tab.on('pageerror', e => errs.push('pageerror: ' + e.message));
  tab.on('console', m => { if (m.type() === 'error' && !/Failed to load resource/.test(m.text())) errs.push('console: ' + m.text().slice(0, 200)); });
  await tab.evaluateOnNewDocument((s, key) => { try { if (!sessionStorage.getItem('__ck')) { sessionStorage.clear(); sessionStorage.setItem('__ck', '1'); sessionStorage.setItem(key, s); } } catch (e) {} }, JSON.stringify(store), KEY);
  await tab.evaluateOnNewDocument(IN_PAGE);
  await tab.goto(APP + '#' + board, { waitUntil: 'load' });
  await tab.waitForFunction(() => window.__mk && window.__mk.renders > 0, { timeout: 15000 }).catch(() => {});
  await Promise.race([tab.evaluate(() => document.fonts.ready.then(() => true)), sleep(5000)]);
  await sleep(200);
  return { tab, errs };
}

const fails = []; const warns = []; const facts = {}; const tall = {};
const fail = (board, cfg, msg) => { fails.push(board + ' [' + cfg + '] ' + msg); };
const warn = (board, cfg, msg) => { warns.push(board + ' [' + cfg + '] ' + msg); };
const wordCheck = (board, cfg, text, where) => {
  const lines = String(text).split('\n');
  WORDS.forEach(([name, re, skip]) => { if (skip && skip.includes(board)) return; const hit = lines.find(l => re.test(l)); if (hit) { fail(board, cfg, name + (where ? ' in ' + where : '') + ': "' + hit.trim().slice(0, 110) + '"'); } });
};

// ---- load: one look at the board in every store and mode
async function checkLoad(browser, board) {
  for (const cfg of LOAD_CFG) {
    const { tab, errs } = await open(browser, board, CFG[cfg]);
    const r = await tab.evaluate(() => {
      const main = document.querySelector('main') || document.getElementById('mk-root'); const mr = main.getBoundingClientRect();
      const out = [...main.querySelectorAll('*')].filter(e => { const b = e.getBoundingClientRect(); return b.width > 0 && b.height > 0 && b.right > mr.right + 2 && getComputedStyle(e).position !== 'fixed' && !e.closest('[style*="overflow-x: auto"], [style*="overflow: auto"], [style*="overflow: hidden"]'); }).slice(0, 3).map(e => (e.textContent || e.tagName).replace(/\s+/g, ' ').trim().slice(0, 50));
      const cut = [...main.querySelectorAll('button, a')].filter(e => e.scrollWidth > e.clientWidth + 2 && getComputedStyle(e).textOverflow !== 'ellipsis' && getComputedStyle(e).overflow !== 'visible').slice(0, 3).map(e => e.textContent.replace(/\s+/g, ' ').trim().slice(0, 50));
      const walk = skip => { const out = []; const w = document.createTreeWalker(main, NodeFilter.SHOW_TEXT, { acceptNode: n => n.parentElement.closest(skip) ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT }); let n; while ((n = w.nextNode())) { out.push(n.nodeValue); } return out.join('\n'); };
      const money = [walk('[data-anycur]')]; const own = walk('[data-anystore]'); // data-anycur: other currencies on purpose; data-anystore: other stores on purpose, for a master only
      const f = {}; try { Object.assign(f, JSON.parse((document.querySelector('[data-mk-facts]') || { getAttribute: () => '{}' }).getAttribute('data-mk-facts') || '{}')); } catch (e) {} document.querySelectorAll('[data-fact]').forEach(e => { f[e.getAttribute('data-fact')] = e.textContent.replace(/\s+/g, ' ').trim(); });
      return { errors: window.__mk.errors.slice(), missing: [...new Set(window.__mk.missing)], text: main.innerText, h1: (document.querySelector('main h1') || {}).textContent || '', wide: document.documentElement.scrollWidth - window.innerWidth, out, cut, money: money.join('\n'), own, anystore: document.querySelectorAll('main [data-anystore]').length, h: document.documentElement.scrollHeight, facts: f, empty: [...main.querySelectorAll('button, a')].filter(e => !e.textContent.trim() && !e.getAttribute('aria-label') && !e.getAttribute('title')).length };
    });
    if (cfg === 'plugsoff') { const left = await tab.evaluate(off => [...new Set([...document.querySelectorAll('main [title^="Added by the plugin "]')].filter(e => { const b = e.getBoundingClientRect(); return b.width > 0 && b.height > 0; }).map(e => e.getAttribute('title').replace('Added by the plugin ', '')).filter(n => off.includes(n)))], PLUGS_OFF);
      if (left.length) fail(board, cfg, 'still shows a part added by a plugin that is switched off in this store: ' + left.join(', ')); }
    if (r.errors.length) fail(board, cfg, 'error on load: ' + r.errors.slice(0, 2).join(' ; '));
    if (errs.length) fail(board, cfg, errs.slice(0, 2).join(' ; '));
    if (r.missing.length) fail(board, cfg, 'holes with no value: ' + r.missing.slice(0, 6).join(', '));
    if (!r.h1.trim() && board !== 'Map') fail(board, cfg, 'no page title');
    if (CFG[cfg].role === 'admin' && r.anystore) fail(board, cfg, 'a store admin sees a part that names other stores');
    if (r.wide > 1) fail(board, cfg, 'the page is ' + r.wide + 'px wider than the screen');
    if (r.out.length) fail(board, cfg, 'sticks out of the page: ' + r.out.join(' | '));
    if (r.cut.length) fail(board, cfg, 'a button is cut off: ' + r.cut.join(' | '));
    if (r.empty) fail(board, cfg, r.empty + ' button(s) with no text and no label');
    wordCheck(board, cfg, r.text, '');
    const site = CFG[cfg].site || 'kiln'; const cloud = CFG[cfg].mode === 'cloud';
    if (site !== 'all') {
      const wrong = { kiln: /¥\s?\d|AED\s?\d/, matcha: /(?<![A-Z])\$\s?\d|AED\s?\d/, dar: /(?<![A-Z])\$\s?\d|¥\s?\d/ }[site];
      const hit = r.money.split('\n').find(l => wrong.test(l) && !(cloud && /\$\d+(\.00)?( a month| on |$)|Free, \$0/.test(l.trim())));
      if (hit) fail(board, cfg, 'money of another store: "' + hit.trim().slice(0, 90) + '"');
    }
    if (site !== 'all' && board !== 'Map') { const other = { kiln: /matchado\.example|daralbunn\.example|Matcha-dō|Dar Al-Bunn/, matcha: /kilnandco\.example|daralbunn\.example|Kiln & Co|Dar Al-Bunn/, dar: /kilnandco\.example|matchado\.example|Kiln & Co|Matcha-dō/ }[site]; const line = r.own.split('\n').find(l => other.test(l)); if (line) fail(board, cfg, 'another store is named: "' + line.trim().slice(0, 100) + '"'); }
    const yen = r.money.split('\n').find(l => /¥[\d,]+\.\d+(?![\d]*[MKkB])/.test(l)); if (yen) fail(board, cfg, 'yen with decimals: "' + yen.trim().slice(0, 80) + '"');
    tall[board] = Math.max(tall[board] || 0, r.h);
    const frame = (canvas[board + '.dc.html'] || {}).h || 0;
    if (frame && r.h > frame + 8 && r.h > 900) fail(board, cfg, 'taller than its frame: ' + r.h + 'px in a ' + frame + 'px frame');
    if (frame && cfg === 'kiln' && r.h < frame - 260 && frame > 900) warn(board, cfg, 'frame is ' + (frame - r.h) + 'px taller than the page');
    Object.keys(r.facts).forEach(k => { const key = (CFG[cfg].site || 'kiln') + (cloud ? '+cloud' : '') + (CFG[cfg].plug ? '+' + cfg : '') + ' ' + k; (facts[key] = facts[key] || {})[board] = r.facts[k]; });
    await tab.close();
  }
}

// ---- undo: every control, one level into what it opens
async function checkUndo(browser, board) {
  for (const cfg of UNDO_CFG) {
    const { tab, errs } = await open(browser, board, CFG[cfg]);
    const base = await tab.evaluate(key => sessionStorage.getItem(key) || '{}', KEY);
    const reset = async () => { await tab.evaluate((key, base, board) => { sessionStorage.setItem(key, base); (window.__mk.fresh || window.__mk.mount)(board); history.replaceState(null, '', '#' + board); }, KEY, base, board); await sleep(35); await tab.evaluate(() => window.__mk.set({ form: null, dr: null, cf: null, pop: null, toasts: [] })); await sleep(20); };
    await reset();
    const quiet = await tab.evaluate(async () => { const a = window.__ck.snap(); await new Promise(r => setTimeout(r, 400)); return window.__ck.diff(a, window.__ck.snap()); });
    if (quiet.length) warn(board, cfg, 'the saved data changes by itself: ' + quiet.join(' ; '));
    // The controls to try: at most two of a kind, so a table of 50 rows is tried twice.
    const picks = await tab.evaluate(() => { const seen = {}; const labs = {}; const out = []; window.__ck.controls().forEach((el, i) => { if (el.getAttribute('role') === 'tab') return; const s = window.__ck.sig(el); seen[s] = (seen[s] || 0) + 1; const lab = window.__ck.label(el); const ord = labs[lab] || 0; labs[lab] = ord + 1; if (seen[s] <= 2) { out.push({ i, label: lab, ord }); } }); return out; });
    const seenForms = {}; let tried = 0; let undone = 0; let formsSent = 0; const simple = []; let pairs = 0;
    const click = (i, inner) => tab.evaluate((i, inner) => { const els = inner === undefined ? window.__ck.controls() : [...document.querySelectorAll('[role="dialog"] [data-on-click]')]; const el = els[inner === undefined ? i : inner]; if (!el) return false; el.click(); return true; }, i, inner);
    // After a click: answer what opened, then prove Cancel and Undo against the snapshot.
    const settle = async (label, redo, rec, recOrd) => {
      await sleep(70);
      let ov = await tab.evaluate(() => window.__ck.overlay()); const direct = !ov.cf && !ov.form;
      const s0 = await tab.evaluate(() => window.__ck.s0);
      if (ov.cf) {
        wordCheck(board, cfg, await tab.evaluate(() => window.__ck.text()), 'the question of "' + label + '"');
        await tab.evaluate(() => { const b = document.querySelector('[data-mk="cf-cancel"]'); if (b) b.click(); }); await sleep(40);
        const d = await tab.evaluate(s => window.__ck.diff(s, window.__ck.snap()), s0);
        if (d.length) fail(board, cfg, 'Cancel of "' + label + '" changed the data: ' + d.join(' ; '));
        await redo(); await sleep(70);
        for (let k = 0; k < 3; k++) {
          const st = await tab.evaluate(() => { const b = document.querySelector('[data-mk="cf-go"]'); if (!b) return null; b.click(); return true; }); if (!st) break; await sleep(60);
          const still = await tab.evaluate(() => { const s = window.__mk.state() || {}; return s.cf ? (s.cfErr || 'open') : ''; }); if (!still) break;
          const must = /Type "(.+)" exactly/.exec(still); await tab.evaluate(t => window.__mk.set({ cfText: t, cfErr: '' }), must ? must[1] : 'Checked by the test'); await sleep(30);
          if (k === 2) fail(board, cfg, 'the question of "' + label + '" cannot be confirmed: ' + still);
        }
        await sleep(60); ov = await tab.evaluate(() => window.__ck.overlay());
      }
      if (ov.form) {
        const def = await tab.evaluate(id => { const f = (window.__mk.inst()._forms || {})[id]; if (!f) return null; return { title: f.title, submit: f.submit, fields: (f.fields || []).map(x => ({ k: x.k, kind: x.kind || 'text', req: !!x.req, len: x.len, min: x.min, max: x.max, label: x.label || '', check: !!x.check })) }; }, ov.form);
        if (def && !seenForms[ov.form]) {
          seenForms[ov.form] = 1;
          def.fields.forEach(x => { if ((x.kind === 'text' || x.kind === 'area') && !x.len) warn(board, cfg, 'form "' + def.title + '": the text field "' + (x.label || x.k) + '" has no length limit'); if (x.kind === 'num' && (x.min === undefined || x.max === undefined)) warn(board, cfg, 'form "' + def.title + '": the number "' + (x.label || x.k) + '" has no ' + (x.min === undefined ? 'smallest' : 'largest') + ' value'); });
          if (!def.submit) warn(board, cfg, 'form "' + def.title + '" has no word on its save button');
          wordCheck(board, cfg, await tab.evaluate(() => window.__ck.text()), 'the form "' + def.title + '"');
          // Send it once, filling what it asks for.
          const TRY = ['Test name', 'test@example.com', 'AB12', '12', 'https://example.com/x'];
          for (let k = 0; k < 9; k++) {
            await tab.evaluate(() => { const b = document.querySelector('[data-mk="fm-submit"]') || document.querySelector('[data-mk="fm-next"]'); if (b) b.click(); }); await sleep(60);
            const fe = await tab.evaluate(() => { const s = window.__mk.state() || {}; return s.form ? (s.fbusy ? null : (s.fe || {})) : null; });
            if (fe && !Object.keys(fe).length) { const next = await tab.evaluate(() => { const b = document.querySelector('[data-mk="fm-next"]'); if (!b) return false; b.click(); return true; }); if (next) { await sleep(40); continue; } } // a form in steps: go on to its last step
            if (!fe || !Object.keys(fe).length) break;
            await tab.evaluate((fe, def, v) => { const s = window.__mk.state(); const fv = Object.assign({}, s.fv || {}); Object.keys(fe).forEach(key => { const x = def.fields.find(y => y.k === key) || {}; fv[key] = x.kind === 'num' ? (x.min !== undefined ? Math.max(x.min, 1) : 1) : v; }); window.__mk.set({ fv, fe: {} }); }, fe, def, TRY[k] || 'Test'); await sleep(30);
          }
          await sleep(820); formsSent++;
          const open2 = await tab.evaluate(() => !!(window.__mk.state() || {}).form);
          if (open2) { warn(board, cfg, 'form "' + def.title + '" could not be sent by the test: ' + JSON.stringify(await tab.evaluate(() => (window.__mk.state() || {}).fe || {})).slice(0, 140)); await tab.evaluate(() => window.__mk.set({ form: null, cf: null })); }
          ov = await tab.evaluate(() => window.__ck.overlay());
        } else { await tab.evaluate(() => window.__mk.set({ form: null })); return; }
      }
      if (ov.toasts.length) wordCheck(board, cfg, ov.toasts.join('\n'), 'the message of "' + label + '"');
      const threw = await tab.evaluate(() => window.__mk.errors.slice(-2)); if (threw.length) { fail(board, cfg, '"' + label + '" throws: ' + threw.join(' ; ')); await tab.evaluate(() => { window.__mk.errors.length = 0; }); }
      if (ov.undo) {
        if (rec !== undefined && direct) { simple.push(Object.assign({ i: rec, label, ord: recOrd }, await tab.evaluate(() => ({ after: window.__ck.snap(), toast: [...document.querySelectorAll('[data-mk="undo"]')].map(b => b.parentElement.textContent.replace(/\s+/g, ' ').trim()).pop() || '' })))); }
        await tab.evaluate(() => { const b = document.querySelector('[data-mk="undo"]'); if (b) b.click(); }); await sleep(60); undone++;
        const d = await tab.evaluate(s => window.__ck.diff(s, window.__ck.snap()), s0);
        if (d.length) fail(board, cfg, 'Undo of "' + label + '" does not give the data back: ' + d.join(' ; '));
      }
    };
    for (const p of picks) {
      await reset(); await tab.evaluate(() => { window.__ck.s0 = window.__ck.snap(); });
      if (!(await click(p.i))) continue; tried++;
      await sleep(50);
      const moved = await tab.evaluate(b => window.__mk.page !== b, board); if (moved) continue;
      const ov = await tab.evaluate(() => window.__ck.overlay());
      if (ov.dr && !ov.cf && !ov.form) {
        wordCheck(board, cfg, await tab.evaluate(() => window.__ck.text()), 'the panel of "' + p.label + '"');
        const inner = await tab.evaluate(() => [...document.querySelectorAll('[role="dialog"] [data-on-click]')].map((e, j) => ({ j, label: window.__ck.label(e) })).filter(x => !/^close$/i.test(x.label)).slice(0, 8));
        for (const a of inner) {
          await reset(); await tab.evaluate(() => { window.__ck.s0 = window.__ck.snap(); });
          await click(p.i); await sleep(50); if (!(await click(0, a.j))) continue; tried++;
          const mv = await tab.evaluate(b => window.__mk.page !== b, board); if (mv) continue;
          await settle(p.label + ' > ' + a.label, async () => { await tab.evaluate(() => window.__mk.set({ cf: null })); const open = await tab.evaluate(() => !!(window.__mk.state() || {}).dr); if (!open) { await click(p.i); await sleep(50); } await click(0, a.j); });
        }
      } else {
        await settle(p.label, async () => { await click(p.i); }, p.i, p.ord);
      }
    }
    // Two changes, then Undo of the older one: the newer change must stay. Tried on changes that write different things.
    await reset(); const s00 = await tab.evaluate(() => window.__ck.snap());
    for (let k = 0, j = 1; k + 1 < simple.length && pairs < 4; j++) {
      if (j >= simple.length || j > k + 6) { k++; j = k; continue; }
      const A = simple[k]; const B = simple[j]; if (!A.toast || A.toast === B.toast) continue;
      const apart = await tab.evaluate((s0, a, b) => { const flat = (v, p, out) => { if (v && typeof v === 'object' && !Array.isArray(v)) { Object.keys(v).forEach(k => flat(v[k], p + '/' + k, out)); } else { out[p] = JSON.stringify(v); } return out; };
        const F0 = flat(JSON.parse(s0), '', {}); const ch = s => { const F = flat(JSON.parse(s), '', {}); return [...new Set([...Object.keys(F0), ...Object.keys(F)])].filter(k => F0[k] !== F[k]); }; const ca = ch(a); const cb = ch(b);
        return ca.length > 0 && cb.length > 0 && !ca.some(x => cb.some(y => x === y || x.startsWith(y + '/') || y.startsWith(x + '/'))); }, s00, A.after, B.after);
      if (!apart) continue;
      await reset(); if (!(await click(A.i))) continue; await sleep(90); const sA = await tab.evaluate(() => window.__ck.snap());
      // the same control again: by its label and its place among the controls with that label, since the first change may have moved the list
      const bi = await tab.evaluate((l, ord) => { const els = window.__ck.controls(); let n = 0; for (let i = 0; i < els.length; i++) { if (window.__ck.label(els[i]) === l) { if (n === ord) return i; n++; } } return -1; }, B.label, B.ord); if (bi < 0) continue;
      await click(bi); await sleep(90);
      const got = await tab.evaluate(() => [...document.querySelectorAll('[data-mk="undo"]')].map(b => b.parentElement.textContent.replace(/\s+/g, ' ').trim()).pop() || ''); if (got !== B.toast) continue; // another row took that place in the list: not the same change
      const sAB = await tab.evaluate(() => window.__ck.snap());
      const pressed = await tab.evaluate(t => { const b = [...document.querySelectorAll('[data-mk="undo"]')].find(b => b.parentElement.textContent.replace(/\s+/g, ' ').trim() === t); if (!b) return false; b.click(); return true; }, A.toast);
      if (!pressed) continue; await sleep(70);
      // what the newer change wrote in this run (it may differ from what it writes alone, when the first change moved the list): those leaves must stay as they were
      const d = await tab.evaluate((s0, sa, sab) => { const flat = (v, p, out) => { if (v && typeof v === 'object' && !Array.isArray(v)) { Object.keys(v).forEach(k => flat(v[k], p + '/' + k, out)); } else { out[p] = JSON.stringify(v); } return out; };
        const F0 = flat(JSON.parse(s0), '', {}); const FA = flat(JSON.parse(sa), '', {}); const FB = flat(JSON.parse(sab), '', {}); const FU = flat(JSON.parse(window.__ck.snap()), '', {});
        const keys = (x, y) => [...new Set([...Object.keys(x), ...Object.keys(y)])].filter(k => x[k] !== y[k]); const ca = keys(F0, FA); const cb = keys(FA, FB);
        if (!ca.length || !cb.length || ca.some(x => cb.some(y => x === y || x.startsWith(y + '/') || y.startsWith(x + '/')))) return null;
        return cb.filter(k => FU[k] !== FB[k]).map(k => k.slice(1) + ': ' + FB[k] + ' -> ' + FU[k]); }, s00, sA, sAB);
      if (!d) continue; pairs++; k++; j = k;
      if (d.length) fail(board, cfg, 'Undo of "' + A.label + '" also changes what "' + B.label + '" did after it: ' + d.join(' ; '));
    }
    if (errs.length) fail(board, cfg, errs.slice(0, 2).join(' ; '));
    if (has('v')) console.log('     ' + board + ' [' + cfg + ']: ' + tried + ' presses, ' + undone + ' undos proven, ' + pairs + ' older undos proven, ' + formsSent + ' forms sent');
    await tab.close();
  }
}

const browser = await puppeteer.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true });
for (const board of names) {
  const f0 = fails.length; const w0 = warns.length;
  try {
    if (ONLY.includes('load') || ONLY.includes('facts')) await checkLoad(browser, board);
    if (ONLY.includes('undo')) await checkUndo(browser, board);
  } catch (e) { fail(board, '-', 'the check itself broke: ' + String(e.message).slice(0, 160)); }
  const mine = fails.slice(f0);
  console.log((mine.length ? 'FAIL ' : 'ok   ') + board + (mine.length ? '\n     ' + [...new Set(mine)].join('\n     ') : ''));
  [...new Set(warns.slice(w0))].forEach(w => console.log('     WARN ' + w));
}
await browser.close();
// The tallest each board gets in any store or mode: `python3 layout.py fit` sets the frames from it.
if (ONLY.includes('load') && LOAD_CFG.length > 3) { const file = path.join(KIT, 'heights.json'); let all = {}; try { all = JSON.parse(fs.readFileSync(file, 'utf8')); } catch (e) {} Object.assign(all, tall); fs.writeFileSync(file, JSON.stringify(all, null, 1)); }
// A fact must read the same on every board that shows it.
let factBad = 0;
if (ONLY.includes('facts')) {
  Object.keys(facts).sort().forEach(k => { const vals = facts[k]; const num = v => (String(v).match(/-?[\d.,]+/) || [String(v)])[0]; const uniq = [...new Set(Object.values(vals).map(num))]; if (uniq.length > 1) { factBad++; console.log('FAIL fact "' + k + '": ' + Object.keys(vals).map(b => b + ' says ' + vals[b]).join(', ')); } });
  console.log('facts: ' + Object.keys(facts).length + ' checked, ' + factBad + ' disagree');
}
console.log(fails.length + factBad ? '\n' + (new Set(fails).size + factBad) + ' problem(s)' : '\nall deep checks pass');
process.exit(fails.length + factBad ? 1 : 0);
