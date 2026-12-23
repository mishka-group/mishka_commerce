// Writes the design's sample world as plain JSON files for Commerce's dev seeds and its test kit:
//   node export-samples.mjs [folder]      default: lib/mishka_commerce/dev/data of this repo
// One folder a store, one file a topic. Money is an integer in the currency's smallest unit, a moment
// is how many minutes (or days) before now it was. Never edit the files: change the design, then run it.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const out = process.argv[2] || path.join(here, '../../../lib/mishka_commerce/dev/data');
const more = fs.readdirSync(path.join(here, 'data')).filter((f) => f.endsWith('.js')).sort()
  .map((f) => fs.readFileSync(path.join(here, 'data', f), 'utf8')).join('\n');
const base = fs.readFileSync(path.join(here, 'data.js'), 'utf8').replace('/*%%MORE_DATA%%*/', () => more);
const D = new Function(base + '\nreturn makeData();')();

const LANG = { English: 'en', 'Español': 'es', '日本語': 'ja', 'العربية': 'ar' };
const ZONE = { kiln: 'America/Los_Angeles', matcha: 'Asia/Tokyo', dar: 'Asia/Dubai' };
// The dev site of the CMS (its name) that each store is.
const SITE = { kiln: 'localhost', matcha: 'site-a', dar: 'site-b' };
const ROLE = { Owner: 'owner', 'Shop manager': 'shop_manager', Packer: 'packer', Support: 'support' };
const none = (v) => (v === undefined || v === '' ? null : v);

// `example.jp` and its like can be registered by anybody, `.example` never: jp.example stands for it.
const safe = (json) => json.replace(/@example\.(?!com\b)([a-z]{2})\b/g, '@$1.example');

const topics = (s) => {
  const minor = (n) => Math.round(n * 10 ** D.CUR[s.cur].dec);
  const mine = (list) => list.filter((x) => x.store === s.id);
  const info = D.STOREINFO[s.id];
  const [main, other] = s.langs.map((l) => LANG[l]);
  const local = main === 'en' ? other : main;
  const buyer = (id) => { const c = D.customers.find((x) => x.id === id); return c ? c.email : null; };
  const sku = (prod, i) => D.prod(prod).variants[i].sku;
  const order = (o, test) => ({ number: o.no, test, buyer: buyer(o.cust), placed_minutes_ago: o.ago0,
    payment: o.pay0, fulfilment: o.ful0, method: o.method, coupon: none(o.coupon), rate: o.shipId,
    lines: o.lines.map((l) => ({ sku: l.sku, quantity: l.qty, unit_price_minor: minor(l.price), total_minor: minor(l.total), sent: l.sent })),
    items_minor: minor(o.sub), discount_minor: minor(o.disc), delivery_minor: minor(o.ship), tax_minor: minor(o.tax),
    total_minor: minor(o.total), refunded_minor: minor(o.refunded0), refund_reason: none(o.why), gift_note: none(o.gift), hold_reason: none(o.hold),
    risk: D.A_RISK[o.id] ? { level: D.A_RISK[o.id][0], reasons: D.A_RISK[o.id][1] } : null });
  const numberOf = (id) => D.listed[s.id].find((o) => o.id === id).no;

  return {
    store: { key: s.id, site: SITE[s.id], name: s.name, sells: s.what, currency: s.cur, languages: s.langs.map((l) => LANG[l]),
      time_zone: ZONE[s.id], home_country: s.home, weight_unit: info.unit.startsWith('Ounces') ? 'imperial' : 'metric',
      legal_name: info.legal, address: info.addr, phone: info.phone, order_prefix: s.prefix, tax_in_prices: s.incl,
      plan: s.plan, goal_minor: minor(D.DASH[s.id].goal) },
    team: D.A_STAFF[s.id].map(([id, name, role]) => ({ key: id, name, role: ROLE[role] })),
    products: mine(D.products).map((p) => { const m = D.meta(p); const t = D.TR[p.id] || ['', '', ''];
      return { key: p.id, status: p.status, type: m.type, icon: p.icon, customs_code: none(m.hs), sold: p.sold, added_days_ago: m.made, sold_out_way: D.bSOLD[p.id] === 'tell' ? 'tell_me' : 'stop',
        texts: { en: { name: p.name, tagline: none(p.tag), description: none(m.desc) }, [local]: { name: none(t[0] || p.local), tagline: none(t[1]), description: none(t[2]) } },
        options: p.opts,
        variants: p.variants.map((v) => ({ sku: v.sku, options: p.opts.length ? v.label.split(' / ') : [], label: v.label, price_minor: minor(v.price),
          compare_at_minor: D.COMPARE[v.sku] ? minor(D.COMPARE[v.sku]) : null, cost_minor: minor(v.price * m.ratio), weight_grams: v.weight, stock: v.stock, tile: v.sw, waiting: p.status === 'live' && D.bSOLD[p.id] === 'tell' ? D.waiters(v.sku, 0) : 0 })) }; }),
    collections: D.COLS[s.id].map(([key, name, kind, what, x]) => ({ key, names: { en: name, [local]: none(x.local) }, kind: kind === 'manual' ? 'hand' : 'rule',
      products: kind === 'manual' ? what : [],
      rules: kind === 'rule' ? what.map(([field, op, value]) => ({ field, op, value: field === 'price' ? minor(value) : value })) : [],
      in_menu: !!x.menu, on_home: !!x.home, hidden: !!x.hidden, note: none(x.note), needs_plugin: none(x.plug), made_days_ago: x.made })),
    stock: { places: D.bPLACES[s.id].map(([key, name, note]) => ({ key, name, note })),
      batches: D.BATCHES[s.id].map(([key, name, , days, lines, from]) => ({ key, name, expected_in_days: days, supplier: from, lines: lines.map(([k, n]) => ({ sku: k, quantity: n })) })),
      moves: D.MOVES.filter((m) => m[0].startsWith(s.prefix + '-')).map(([k, n, why, ago, who, note]) => ({ sku: k, quantity: n, reason: why, minutes_ago: ago, by: who, note: none(note) })) },
    customers: mine(D.customers).map((c) => ({ key: c.id, name: c.name, local_name: none(c.local), email: c.email, since_days: c.since, tags: D.CTAGS[c.id] || [],
      address: { line1: c.street, city: c.city, region: none(c.region), postcode: none(c.zip), country: c.cc },
      tax_number: none(D.TAX_BASE[c.id]),
      credit: (D.CREDIT_BASE[c.id] || []).map(([n, kind, reason, days]) => ({ amount_minor: minor(n), kind, reason, days_ago: days })) })),
    delivery: { zones: D.ZONES[s.id].map(([key, name, countries, rates]) => ({ key, name, countries,
        rates: D.SHIP[s.id].filter((r) => rates.includes(r[0])).map(([k, n, , price, free, eta, kg]) => ({ key: k, name: n, price_minor: minor(price), free_from_minor: free ? minor(free) : null, takes: eta, per_extra_kg_minor: minor(kg) })) })),
      pickup: D.DS_PLACES[s.id].map(([key, name, address, hours, ready]) => ({ key, name, address, hours, ready_in: ready })),
      local: (({ on, by, zips, far, price, min, eta }) => ({ on, by: by === 'zip' ? 'postcode' : 'distance', postcodes: zips ? zips.split(', ') : [], km: far, price_minor: minor(price), from_minor: minor(min), takes: eta }))(D.DS_LOCAL[s.id]) },
    offers: { discounts: D.discBase(s).map((d) => ({ key: d.id.split('-')[1], name: d.name, code: none(d.code), kind: { pct: 'percent', amount: 'amount', ship: 'free_delivery' }[d.kind],
        percent: d.kind === 'pct' ? d.val : null, amount_minor: d.kind === 'amount' ? minor(d.val) : null, cart_from_minor: minor(d.min), first_order_only: d.first,
        once_per_customer: d.once, limit: d.limit || null, state: d.state, starts_days_ago: d.from, ends_days_ago: d.to === -1 ? null : d.to })),
      segments: D.SEGS.filter((g) => g[4] === '*' || g[4] === s.id).map(([key, name, note, conditions]) => ({ key, name, note, conditions: conditions.map(([field, op, value]) => ({ field, op, value })) })) },
    orders: [...D.listed[s.id].map((o) => order(o, false)), ...mine(D.A_TESTS).map((o) => order(o, true))],
    returns: [...D.RETURNS[s.id], ...D.RET_MORE[s.id]].map(([key, id, reason, state, ago]) => { const i = D.RET_INFO[key];
      return { key, order: numberOf(id), reason, state, asked_minutes_ago: ago, kind: i.cat, wants: { money: 'money', swap: 'replacement', credit: 'store_credit' }[i.wants], line: i.line, quantity: i.qty, photos: i.photos, note: i.note }; }),
    carts: D.CARTS[s.id].map(([who, value, ago, stage, reminded], i) => ({ buyer: who.includes('@') ? who : null, value_minor: minor(value), left_minutes_ago: ago, stage, reminded,
      device: D.CART_INFO[s.id][i][0].toLowerCase(), came_from: D.CART_INFO[s.id][i][1], code: none(D.CART_INFO[s.id][i][2]), lines: D.CART_LINES[s.id][i].map(([p, v, n]) => ({ sku: sku(p, v), quantity: n })) })),
    currencies: D.SHOWCUR[s.id].map(([code, , rate]) => ({ code, rate: String(rate) })),
    flow: D.flow(s.id, {}).map((f) => ({ key: f.id, name: f.k, needs_plugin: none(f.plug), who: D.FLOW_WHO[f.id], target_hours: D.FLOW_HRS[f.id], buyer_sees: D.FLOW_SEEN[f.id] })),
    fields: D.CFIELDS[s.id].map(([key, record, name, id, kind, shows, plugin, translated, , choices]) => ({ key, record, name, field: id, kind, shows, needs_plugin: none(plugin), translated, choices })),
    rules: D.RULES[s.id].map(([key, name, when, conditions, actions, on]) => ({ key, name, when, conditions: conditions.map(([field, op, value]) => ({ field, op, value: field === 'Order total' ? minor(value) : none(value) })), actions, on })),
  };
};

for (const s of D.STORES) {
  const folder = path.join(out, s.id);
  fs.mkdirSync(folder, { recursive: true });
  for (const [topic, rows] of Object.entries(topics(s))) fs.writeFileSync(path.join(folder, `${topic}.json`), safe(JSON.stringify(rows, null, 2)) + '\n');
}
