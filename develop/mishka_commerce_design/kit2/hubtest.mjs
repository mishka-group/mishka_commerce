// Checks the one-download chain: runs a board the way a downloaded copy runs (on its own, ?hub=1) and walks through the boards in place.
//   node hubtest.mjs [shots_dir]
import puppeteer from '/Users/shahryar/Documents/Programming/Elixir/videos/mishka-cms-intro/node_modules/puppeteer-core/lib/puppeteer/puppeteer-core.js';
import path from 'node:path';
const KIT = path.dirname(new URL(import.meta.url).pathname);
const APP = 'file://' + path.join(path.dirname(KIT), 'preview', 'app.html');
const shots = process.argv[2];
const sleep = ms => new Promise(r => setTimeout(r, ms));
const browser = await puppeteer.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true });
let bad = 0;
async function run(start, steps) {
  const tab = await browser.newPage(); await tab.setViewport({ width: 1440, height: 1000 });
  const errs = []; tab.on('pageerror', e => errs.push(e.message));
  await tab.goto(APP + '?hub=1#' + start, { waitUntil: 'load' }); await sleep(700);
  const h1 = () => tab.evaluate(() => (document.querySelector('h1') || {}).textContent || '');
  const check = async (label, want) => { await sleep(450); const got = await h1(); const info = await tab.evaluate(() => ({ page: window.__mk.page, kids: window.__mk.kids, errors: window.__mk.errors, url: location.href.split('/').pop() }));
    const ok = got.indexOf(want) >= 0 && info.page === start && !info.errors.length && !errs.length; if (!ok) { bad++; }
    console.log((ok ? 'ok  ' : 'BAD ') + start + ' > ' + label + ': h1 "' + got.trim().slice(0, 40) + '" kids ' + JSON.stringify(info.kids) + (info.errors.length ? ' errors ' + JSON.stringify(info.errors) : '') + (errs.length ? ' pageerrors ' + JSON.stringify(errs) : '') + ' ' + info.url);
    if (shots) { await tab.screenshot({ path: path.join(shots, 'hub-' + start + '-' + label.replace(/\W+/g, '-') + '.png') }); } };
  for (const [label, act, want] of steps) {
    if (act === 'back') { await tab.goBack().catch(() => {}); await tab.evaluate(() => history.length); }
    else if (act.startsWith('text:')) { await tab.evaluate(t => { const el = [...document.querySelectorAll('button')].find(b => b.textContent.trim() === t); if (el) { el.click(); } else { throw new Error('no button ' + t); } }, act.slice(5)); }
    else { await tab.evaluate(sel => { const el = document.querySelector(sel); if (!el) { throw new Error('nothing matches ' + sel); } el.click(); }, act); }
    await check(label, want);
  }
  await tab.close();
}
await run('Map', [
  ['open Overview', 'a[href="Main.dc.html"]', 'Store overview'],
  ['menu Orders', 'nav a[href="Orders.dc.html"]', 'Orders'],
  ['a row', 'a.mk-stretch[href="Order.dc.html"]', 'Order KC-'],
  ['Mark as packed', 'text:Mark as packed', 'Order KC-'],
  ['menu Overview', 'nav a[href="Main.dc.html"]', 'Store overview'],
  ['back', 'back', 'Order KC-'],
  ['back again', 'back', 'Orders'],
  ['back to Overview', 'back', 'Store overview'],
  ['back to Map', 'back', 'How the pages connect'],
]);
await run('Main', [
  ['menu Orders', 'nav a[href="Orders.dc.html"]', 'Orders'],
  ['a row', 'a.mk-stretch[href="Order.dc.html"]', 'Order KC-'],
  ['crumb Orders', 'main a[href="Orders.dc.html"]', 'Orders'],
  ['menu Overview', 'nav a[href="Main.dc.html"]', 'Store overview'],
  ['a live row', 'main a.mk-row[href="Order.dc.html"]', 'Order KC-'],
  ['back', 'back', 'Store overview'],
]);
await browser.close();
console.log(bad ? bad + ' problems' : 'the chain works');
process.exit(bad ? 1 : 0);
