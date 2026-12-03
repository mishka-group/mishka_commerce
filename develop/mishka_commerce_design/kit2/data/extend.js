  // Step 5: what a shop adds on top of the core. A plugin is a package of mishka_installer: it fills slots of the boards and listens to events.
  // What an admin changes here lives in the shared store: plug {'store:id': true or false}, plugAdd [ids taken from the library], plugVer {id: version after an update}.
  // lib: false is installed in the sample world, true waits in the library. needed: Commerce does not run without it. on: the stores it is on in by default.
  D.PLUGS = [
    { id: 'pay', name: 'Mishka Pay', by: 'Mishka', kind: 'official', ver: '1.4.2', next: '', needed: true, lib: false, price: 'Free', icon: 'card', tile: '#f2f1fc', ink: '#4f4bcc', on: ['kiln', 'matcha', 'dar'],
      what: 'Takes the money: providers, ways to pay, refunds, payouts and tax.',
      slots: ['commerce:payments:providers', 'commerce:provider:methods', 'commerce:provider:side', 'commerce:tax:services'], events: ['commerce:payment:before_charge', 'commerce:refund:before_send', 'commerce:tax:before_calculate'],
      adds: [['Providers', 'Stripe, PayPal, Cash on delivery and Bank transfer', 'Providers'], ['Board', 'Payments', 'Providers'], ['Board', 'Tax', 'Tax'], ['Board', 'Payouts', 'Payouts']], may: ['Read orders and carts', 'Write payments and refunds', 'Keep the keys of a provider, encrypted'] },
    { id: 'automation', name: 'Mishka Automation', by: 'Mishka', kind: 'official', ver: '0.9.0', next: '', needed: false, lib: false, price: 'Free', icon: 'flow', tile: '#eef1fb', ink: '#3d55b8', on: ['kiln', 'matcha', 'dar'],
      what: 'Workflows that start at a step of an order, a cart that was left or a rule of the store.',
      slots: ['commerce:carts:recovery', 'commerce:order:steps'], events: ['commerce:order:before_step', 'commerce:cart:left', 'commerce:stock:ran_low', 'commerce:rule:before_run'],
      adds: [['Workflows', 'One or more at every step of an order', 'Flow'], ['Reminders', 'The emails of a cart that was left', 'Carts'], ['Rules', 'The "then" of a custom rule', 'Rules']], may: ['Read orders, carts and buyers', 'Send through the channels of the CMS', 'Write notes on an order'] },
    { id: 'labels', name: 'Parcel labels', by: 'Mishka', kind: 'official', ver: '2.0.3', next: '2.1.0', needed: false, lib: false, price: 'Free', icon: 'truck', tile: '#fbf0e3', ink: '#8a5a00', on: ['kiln', 'matcha', 'dar'],
      what: 'Buys and prints the label of a courier, and follows the parcel to the door.',
      slots: ['commerce:fulfilment:carriers', 'commerce:shipping:carriers', 'commerce:order:timeline', 'commerce:shipment:actions'], events: ['commerce:order:before_step', 'commerce:shipping:rates', 'commerce:shipment:moved'],
      adds: [['Couriers', 'USPS, Yamato Transport, Aramex and DHL Express', 'Shipping'], ['Events', 'Label bought, picked up, at the door', 'Shipment']], may: ['Read orders and addresses', 'Write parcels and tracking', 'Call the courier of the store'],
      news: 'Return labels by QR code, and a faster tracking page.' },
    { id: 'warehouse', name: 'Warehouse', by: 'Mishka', kind: 'official', ver: '1.1.0', next: '', needed: false, lib: false, price: 'Free', icon: 'layers', tile: '#f2f1ec', ink: '#5c5a54', on: ['kiln'],
      what: 'Shelves, a pick list and one more step of the order: Picked.',
      slots: ['commerce:order:steps', 'commerce:stock:locations'], events: ['commerce:order:before_step', 'commerce:stock:before_move'],
      adds: [['Order step', 'Picked, between Paid and Packed', 'Flow'], ['Stock', 'A shelf for every variant', 'Stock'], ['Fulfilment', 'The lane "To pick" and the pick list', 'Fulfilment']], may: ['Read orders and stock', 'Write the step of an order', 'Write stock moves'] },
    { id: 'reviews', name: 'Product reviews', by: 'Northwind Studio', kind: 'community', ver: '3.2.1', next: '3.3.0', needed: false, lib: false, price: 'Free', icon: 'star', tile: '#fdf8ea', ink: '#8a5a00', on: ['kiln', 'matcha', 'dar'],
      what: 'Stars and reviews from buyers, asked for by email after delivery.',
      slots: ['commerce:product:main', 'commerce:products:columns', 'commerce:collections:rules', 'commerce:storefront:blocks'], events: ['commerce:order:before_step', 'commerce:product:before_show'],
      adds: [['Email', 'Ask for a review, 7 days after delivery', 'Emails'], ['Block', 'Stars and reviews, for the page builder', 'Kit'], ['Column', 'Stars in the list of products', 'Products']], may: ['Read orders and products', 'Write reviews', 'Send one email for each order'],
      news: 'Photos in a review, and a reply from the store.' },
    { id: 'gifts', name: 'Gift notes', by: 'Paper Crane', kind: 'community', ver: '1.0.4', next: '', needed: false, lib: false, price: 'Free', icon: 'gift', tile: '#fbeef1', ink: '#a23a52', on: ['kiln', 'dar'],
      what: 'A note from the buyer, printed on the slip with no prices.',
      slots: ['commerce:order:main', 'commerce:orders:columns', 'commerce:storefront:blocks'], events: ['commerce:order:before_place', 'commerce:order:before_print'],
      adds: [['Card', 'The note on the board of an order', 'Order'], ['Column', 'Note, in the list of orders', 'Orders'], ['Block', 'A gift box at the checkout', 'Kit'], ['Field', 'Gift note, on an order', 'Fields']], may: ['Read orders', 'Write one field of an order'] },
    { id: 'migration', name: 'Mishka Migration', by: 'Mishka', kind: 'official', ver: '0.4.0', next: '', needed: false, lib: false, price: 'Free', icon: 'swap', tile: '#e9f6ef', ink: '#177a53', on: ['kiln', 'matcha', 'dar'],
      what: 'Brings a WooCommerce shop over: products, variants, photos, buyers, orders and the old addresses.',
      slots: ['commerce:io:sources'], events: ['commerce:io:before_import'],
      adds: [['Import', 'WooCommerce as a source, on every board', 'Products']], may: ['Read a shop you connect', 'Write products, buyers and orders'] },
    { id: 'giftcards', name: 'Gift cards', by: 'Mishka', kind: 'official', ver: '1.0.0', next: '', needed: false, lib: true, price: 'Free', icon: 'receipt', tile: '#f2f1fc', ink: '#4f4bcc', on: [],
      what: 'Cards with a balance, sold as a product and spent as a way to pay.', slots: ['commerce:discounts:kinds', 'commerce:provider:methods', 'commerce:product_edit:kinds'], events: ['commerce:payment:before_charge'], adds: [['Product kind', 'Gift card', 'ProductEdit'], ['Way to pay', 'Gift card balance', 'Providers']], may: ['Read orders', 'Write payments'] },
    { id: 'digital', name: 'Digital goods', by: 'Mishka', kind: 'official', ver: '0.8.0', next: '', needed: false, lib: true, price: 'Free', icon: 'download', tile: '#eef1fb', ink: '#3d55b8', on: [],
      what: 'Files and licence keys, delivered by a link after the money arrives.', slots: ['commerce:product_edit:kinds', 'commerce:order:main'], events: ['commerce:order:before_step'], adds: [['Product kind', 'A file or a key', 'ProductEdit'], ['Email', 'Your download', 'Emails']], may: ['Read orders', 'Keep files in the storage of the CMS'] },
    { id: 'subs', name: 'Subscriptions', by: 'Mishka', kind: 'official', ver: '0.6.0', next: '', needed: false, lib: true, price: 'Free', icon: 'loop', tile: '#e9f6ef', ink: '#177a53', on: [],
      what: 'A product that renews: weekly coffee, a monthly box. Uses the plans and invoices of Mishka Pay.', slots: ['commerce:product_edit:kinds', 'commerce:customer:side', 'commerce:overview:cards'], events: ['commerce:payment:before_charge', 'commerce:order:before_step'], adds: [['Product kind', 'Subscription', 'ProductEdit'], ['Card', 'Money that comes every month', 'Main']], may: ['Read orders and buyers', 'Write orders on a schedule'] },
    { id: 'loyalty', name: 'Loyalty points', by: 'Northwind Studio', kind: 'community', ver: '2.4.0', next: '', needed: false, lib: true, price: 'Paid', icon: 'spark', tile: '#fdf8ea', ink: '#8a5a00', on: [],
      what: 'Points for every order, spent as a discount.', slots: ['commerce:customers:groups', 'commerce:customer:timeline', 'commerce:discounts:kinds', 'commerce:overview:cards'], events: ['commerce:order:before_step', 'commerce:cart:before_price'], adds: [['Discount kind', 'Points', 'Discounts'], ['Group', 'Members of the club', 'Customers']], may: ['Read orders and buyers', 'Change the price of a cart'] },
    { id: 'sms', name: 'SMS and chat notices', by: 'Relay Works', kind: 'community', ver: '1.3.2', next: '', needed: false, lib: true, price: 'Paid', icon: 'chat', tile: '#eef1fb', ink: '#3d55b8', on: [],
      what: 'The emails of the store, also as SMS or in a chat app.', slots: ['commerce:emails:channels'], events: ['commerce:email:before_send'], adds: [['Channel', 'SMS and chat, next to email', 'Emails']], may: ['Read the phone of a buyer', 'Send through your SMS account'] },
    { id: 'liverates', name: 'Live courier rates', by: 'Relay Works', kind: 'community', ver: '1.1.0', next: '', needed: false, lib: true, price: 'Paid', icon: 'route', tile: '#fbf0e3', ink: '#8a5a00', on: [],
      what: 'The price of the courier for this parcel, asked at the checkout.', slots: ['commerce:shipping:rates'], events: ['commerce:shipping:rates'], adds: [['Rate', 'Worked out by the courier', 'Shipping']], may: ['Read carts and addresses', 'Call the courier of the store'] },
    { id: 'books', name: 'Accounting export', by: 'Ledgerline', kind: 'community', ver: '2.0.0', next: '', needed: false, lib: true, price: 'Paid', icon: 'book', tile: '#f2f1ec', ink: '#5c5a54', on: [],
      what: 'Every payout, fee and refund posted to your books by itself.', slots: ['commerce:payouts:exports'], events: ['commerce:payout:paid', 'commerce:refund:before_send'], adds: [['Export', 'A line in the books for each payout', 'Payouts']], may: ['Read payouts, fees and refunds'] },
    { id: 'sap', name: 'SAP connector', by: 'Mishka', kind: 'enterprise', ver: '1.0.0', next: '', needed: false, lib: true, price: 'Enterprise', icon: 'server', tile: '#f2f1ec', ink: '#17161a', on: [],
      what: 'Products, stock, prices and orders in step with SAP, both ways.', slots: ['commerce:io:sources', 'commerce:stock:locations', 'commerce:order:steps'], events: ['commerce:io:before_import', 'commerce:io:before_export', 'commerce:order:before_step', 'commerce:stock:before_move'], adds: [['Import and export', 'SAP as a source and a target, on every board', 'Products'], ['Order step', 'Sent to SAP', 'Flow']], may: ['Read and write products, stock and orders', 'Call your SAP system'] },
    { id: 'dsd', name: 'Direct store delivery', by: 'Mishka', kind: 'enterprise', ver: '0.9.0', next: '', needed: false, lib: true, price: 'Enterprise', icon: 'pin', tile: '#f2f1ec', ink: '#17161a', on: [],
      what: 'Route sales: a driver delivers to shops, takes orders on the way and settles at the end of the day.', slots: ['commerce:order:steps', 'commerce:fulfilment:carriers', 'commerce:io:sources'], events: ['commerce:order:before_step', 'commerce:stock:before_move', 'commerce:io:before_export'], adds: [['Order steps', 'Loaded on the van, handed over', 'Flow'], ['Courier', 'Your own drivers and routes', 'Fulfilment']], may: ['Read and write orders and stock', 'Follow a driver on the route'] }];
  D.PLUG_KIND = { official: ['Made by Mishka', 'info'], community: ['Community', 'mute'], enterprise: ['Enterprise', 'dark'] };
  D.plug = function (id) { return D.PLUGS.filter(function (p) { return p.id === id; })[0] || null; };
  // Is this plugin on in this store, with the switches of the admin applied?
  D.plugOn = function (S, sid, id) { var p = D.plug(id); if (!p) { return false; } var here = (S && S.plugAdd) || []; if (p.lib && here.indexOf(id) < 0) { return false; } if ((S && S.plugGone || []).indexOf(id) >= 0) { return false; }
    var v = ((S && S.plug) || {})[sid + ':' + id]; return v === undefined ? p.on.indexOf(sid) >= 0 : !!v; };
  // Why a plugin cannot be switched off in a store right now ('' when it can). orders: the orders of that store. Every board that offers the switch asks here,
  // so a plugin never leaves while work that needs it is under way.
  D.plugBusy = function (S, sid, id, orders) { var p = D.plug(id); if (!p) { return ''; } if (p.needed) { return 'Commerce cannot take money without ' + p.name + '.'; } var L = D.lanes(orders || []);
    if (id === 'warehouse') { var w = L.pick.length; return w ? D.many(w, 'order') + (w === 1 ? ' waits' : ' wait') + ' for its pick list. Pick ' + (w === 1 ? 'it' : 'them') + ' first.' : ''; }
    if (id === 'labels') { var n = L.packed.length + L.way.length; return n ? D.many(n, 'parcel') + (n === 1 ? ' carries' : ' carry') + ' a label of this plugin. ' + (n === 1 ? 'It has' : 'They have') + ' to arrive first.' : ''; }
    if (id === 'automation') { var a = D.flowSum(S, sid).autos; var own = D.rulesNow(S, sid).filter(function (r) { return r.on; }).length; var rem = D.builtRules(S, sid).filter(function (r) { return r.group === 'Carts' && r.on; }).length;
      var uses = [a ? D.many(a, 'workflow') + ' of the order steps (Order flow)' : '', own ? D.many(own, 'rule') + ' of your own (Rules)' : '', rem ? D.many(rem, 'cart reminder') + ' (Abandoned carts)' : ''].filter(function (x) { return x; });
      return uses.length ? 'It runs ' + uses.join(uses.length > 2 ? ', ' : ' and ').replace(/, ([^,]*)$/, ' and $1') + '. Switch ' + (a + own + rem === 1 ? 'it' : 'them') + ' off first.' : ''; }
    return ''; };
  // Every plugin with its state: here (installed), stores (where it is on), ver (after an update), upd (an update waits).
  D.plugsNow = function (S) { var add = (S && S.plugAdd) || []; var gone = (S && S.plugGone) || []; var ver = (S && S.plugVer) || {};
    return D.PLUGS.map(function (p) { var here = (p.lib ? add.indexOf(p.id) >= 0 : true) && gone.indexOf(p.id) < 0; var stores = here ? D.STORES.filter(function (s) { return D.plugOn(S, s.id, p.id); }).map(function (s) { return s.id; }) : [];
      var sl = D.plugSlots(p); return Object.assign({}, p, { slots: sl, places: D.slotPlaces(sl), here: here, stores: stores, ver: ver[p.id] || p.ver, upd: here && !!p.next && !ver[p.id], kindText: D.PLUG_KIND[p.kind][0], kindTone: D.PLUG_KIND[p.kind][1] }); }); };
  // A slot is one name (an event of mishka_installer). The same slot can be drawn on several boards: each drawing is a place.
  // A plugin claims only the slots a board really draws (D.SLOTLIST, made by the build from the pages); a name no page draws is left out until a board draws it.
  D.plugSlots = function (p) { var L = D.SLOTLIST; return !L ? p.slots.slice() : p.slots.filter(function (n) { return L.some(function (x) { return x.n === n; }); }); };
  D.slotPlaces = function (names) { var L = D.SLOTLIST; return !L ? names.length : L.filter(function (x) { return names.indexOf(x.n) >= 0; }).length; };
  // One count for every board that names plugins. sid null counts the whole install (a master in All stores).
  D.plugSum = function (S, sid) { var all = D.plugsNow(S); var here = all.filter(function (p) { return p.here; }); var on = sid ? here.filter(function (p) { return p.stores.indexOf(sid) >= 0; }) : here.filter(function (p) { return p.stores.length; });
    var sl = D.slotSum(S, sid);
    return { installed: here.length, on: on.length, off: here.length - on.length, updates: here.filter(function (p) { return p.upd; }).length, library: all.length - here.length, slotsUsed: sl.full, slots: sl.all, names: on.map(function (p) { return p.name; }) }; };
  // The slots of the boards (D.SLOTLIST is made by the build from the pages) with the plugins that fill each one in this store.
  D.slotsNow = function (S, sid) { var on = D.plugsNow(S).filter(function (p) { return p.here && (sid ? p.stores.indexOf(sid) >= 0 : p.stores.length); });
    return (D.SLOTLIST || []).map(function (x) { return { n: x.n, f: x.f, what: x.what, by: on.filter(function (p) { return p.slots.indexOf(x.n) >= 0; }) }; }); };
  // The slots by name, each with the boards it is drawn on: {n, what, boards [file], by [plugins]}. Every count of slots reads this.
  D.slotNames = function (S, sid) { var out = []; var at = {}; D.slotsNow(S, sid).forEach(function (x) { var y = at[x.n]; if (!y) { y = at[x.n] = { n: x.n, what: x.what, boards: [], by: x.by }; out.push(y); } if (y.boards.indexOf(x.f) < 0) { y.boards.push(x.f); } if (!y.what && x.what) { y.what = x.what; } }); return out; };
  // One count of slots for every board: all (names), full (names a plugin that is on fills), empty, places (drawings on the boards) and placesFull.
  D.slotSum = function (S, sid) { var names = D.slotNames(S, sid); var full = names.filter(function (x) { return x.by.length; });
    return { all: names.length, full: full.length, empty: names.length - full.length, places: names.reduce(function (a, x) { return a + x.boards.length; }, 0), placesFull: full.reduce(function (a, x) { return a + x.boards.length; }, 0), boards: Object.keys(names.reduce(function (o, x) { x.boards.forEach(function (b) { o[b] = 1; }); return o; }, {})).length }; };
  // Server events of mishka_installer: a plugin listens and can change what Commerce does. name, when it runs, what a listener may do.
  D.EVENTS_IN = [['commerce:cart:before_price', 'A cart is priced', 'Change a price or add a line, such as points or a bundle price'], ['commerce:order:before_place', 'The buyer presses Pay', 'Stop the checkout with a reason, or add a field'], ['commerce:payment:before_charge', 'The money is asked for', 'Take the payment: a provider of Mishka Pay'],
    ['commerce:shipping:rates', 'The rates of a cart are listed', 'Add, change or hide a rate'], ['commerce:tax:before_calculate', 'Tax of a cart is worked out', 'Answer with the tax: the service of the provider'], ['commerce:order:before_step', 'An order reaches a step', 'Do work at the step, or hold the order until it is done'],
    ['commerce:refund:before_send', 'Money goes back', 'Send the refund through the provider'], ['commerce:order:before_print', 'A slip or an invoice is made', 'Add lines to the paper'], ['commerce:stock:before_move', 'Stock goes in or out', 'Follow it in another system'], ['commerce:stock:ran_low', 'A variant runs low', 'Tell someone, or order more'],
    ['commerce:cart:left', 'A cart is left for 30 minutes', 'Start a reminder'], ['commerce:shipment:moved', 'The courier reports', 'Write the event to the parcel'], ['commerce:product:before_show', 'A product page is built', 'Add a piece, such as stars'], ['commerce:email:before_send', 'An email is about to go', 'Send it on another channel too'],
    ['commerce:payout:paid', 'A payout reaches the bank', 'Post it to the books'], ['commerce:io:before_import', 'Records come in', 'Read another format or system'], ['commerce:io:before_export', 'Records go out', 'Write another format or system'], ['commerce:rule:before_run', 'A rule of the store holds', 'Do the "then" of the rule']];
  D.eventsNow = function (S, sid) { var on = D.plugsNow(S).filter(function (p) { return p.here && (sid ? p.stores.indexOf(sid) >= 0 : p.stores.length); });
    return D.EVENTS_IN.map(function (e) { return { n: e[0], when: e[1], may: e[2], by: on.filter(function (p) { return p.events.indexOf(e[0]) >= 0; }) }; }); };
  // What Commerce tells the outside: the events of a webhook, and the "when" of a custom rule. name, what happened, the record it carries.
  D.EVENTS_OUT = [['order.placed', 'An order is placed', 'order'], ['order.paid', 'The money arrived', 'order'], ['order.step_changed', 'An order reached a step', 'order'], ['order.shipped', 'The courier took the parcel', 'order'], ['order.delivered', 'The parcel is at the door', 'order'], ['order.cancelled', 'An order was cancelled', 'order'],
    ['refund.created', 'Money went back to a buyer', 'refund'], ['return.opened', 'A buyer asked to send something back', 'return'], ['product.created', 'A product was added', 'product'], ['product.updated', 'A product was changed', 'product'], ['stock.changed', 'Stock went in or out', 'variant'], ['stock.low', 'A variant runs low', 'variant'],
    ['cart.left', 'A cart was left for 30 minutes', 'cart'], ['cart.recovered', 'A cart that was left became an order', 'cart'], ['customer.created', 'A new buyer', 'customer'], ['discount.used', 'A code was used on an order', 'discount'], ['payout.paid', 'A payout reached the bank', 'payout']];

  // Order flow. The steps of an order are a list a store can change: its own steps, the step of a plugin, and the workflows each step starts.
  // Changes live in the shared store: flowName {'store:step': name}, flowAdd {store: [{id, k, after, who, hrs}]}, flowWho and flowHrs {'store:step': value}, flowOff {'store:step:i': true} for a workflow that is switched off.
  D.FLOW_WHO = { placed: 'The buyer', paid: 'The provider', picked: 'Warehouse team', packed: 'Packing team', shipped: 'The courier', delivered: 'The courier' };
  D.FLOW_HRS = { placed: 0, paid: 1, picked: 4, packed: 24, shipped: 24, delivered: 96 }; // the target: hours an order may wait before it reaches the step
  D.FLOW_TEAMS = ['The buyer', 'The provider', 'Warehouse team', 'Packing team', 'Support team', 'The courier', 'Nobody, it happens by itself'];
  // The steps of a store as they are now. orders: the orders of that store (sim.orders of one store), to count who waits where; leave it out for names only.
  // n is the number of orders that reached the step and wait for the next one. The lanes of Fulfilment are the same orders: lanes names the lane a step reads.
  D.flowNow = function (S, sid, orders) { S = S || {}; var nm = S.flowName || {}; var who = S.flowWho || {}; var hrs = S.flowHrs || {}; var off = S.flowOff || {};
    var f = D.flow(sid, S).filter(function (s) { return !s.plug || D.plugOn(S, sid, s.plug.toLowerCase()); }).map(function (s) { return Object.assign({}, s, { core: !s.plug, own: false }); });
    ((S.flowAdd || {})[sid] || []).forEach(function (a) { var at = f.map(function (s) { return s.id; }).indexOf(a.after); f.splice(at < 0 ? f.length - 1 : at + 1, 0, { id: a.id, k: a.k, icon: 'flag', by: 'this store', plug: '', auto: [], when: 'The step ' + a.k + ' is done', core: false, own: true, who0: a.who, hrs0: a.hrs }); });
    var L = orders ? D.lanes(orders, S) : null; var pick = f.some(function (s) { return s.id === 'picked'; });
    var count = { placed: orders ? orders.filter(function (o) { return o.pay === 'pending'; }).length : 0, paid: L ? (pick ? L.pick.length : L.pack.length) : 0, picked: L ? L.pack.length : 0, packed: L ? L.packed.length : 0, shipped: L ? L.way.length : 0, delivered: L ? L.done.length : 0 };
    var lane = { paid: pick ? 'pick' : 'pack', picked: 'pack', packed: 'packed', shipped: 'way', delivered: 'done' };
    return f.map(function (s, i) { var key = sid + ':' + s.id; var mine = ((S.flowWf || {})[sid] || []).filter(function (w) { return w.step === s.id; });
      var auto = (s.auto || []).map(function (a, j) { var b = D.FLOW_BUILT[a]; if (b) { var r = D.builtRules(S, sid).filter(function (x) { return x.id === b; })[0]; return { t: r.t, i: j, on: r.on, built: b, key: r.key }; } return { t: a, i: j, on: !off[key + ':' + j] }; })
        .concat(mine.map(function (w) { return { t: w.t, i: w.id, on: !off[key + ':' + w.id], made: true }; }));
      return Object.assign({}, s, { no: i + 1, k: nm[key] || s.k, k0: s.k, renamed: !!nm[key] && nm[key] !== s.k, who: who[key] || s.who0 || D.FLOW_WHO[s.id] || 'Packing team', hrs: hrs[key] !== undefined ? hrs[key] : (s.hrs0 !== undefined ? s.hrs0 : (D.FLOW_HRS[s.id] || 0)),
        n: count[s.id] || 0, lane: lane[s.id] || '', auto: auto, autoOn: auto.filter(function (a) { return a.on && !a.built; }).length, store: sid }); }); };
  // A workflow of a step that is in truth a built-in rule: one switch, read and written where the rule lives (Rules, Fulfilment), so the two can never disagree.
  D.FLOW_BUILT = { 'Send the tracking link': 'mail' };
  // The step a built-in rule is also a workflow of, for the boards that show the rule.
  D.ruleStep = function (id) { var a = Object.keys(D.FLOW_BUILT).filter(function (k) { return D.FLOW_BUILT[k] === id; })[0]; if (!a) { return ''; } return Object.keys(D.FLOW_AUTO).filter(function (s) { return D.FLOW_AUTO[s].indexOf(a) >= 0; })[0] || ''; };
  // Workflows a store can add to a step on Order flow: ready ones, or one with a name of its own. Kept in flowWf {store: [{id, step, t}]}.
  D.FLOW_WF = ['Tell the team in the notification centre', 'Email the buyer', 'Add a tag to the buyer', 'Add a task for the support team', 'Post to the team channel', 'Ask for a review after 7 days', 'Send the order to the accounting system'];
  D.flowSum = function (S, sid) { var f = D.flowNow(S, sid); return { steps: f.length, own: f.filter(function (s) { return s.own; }).length, plug: f.filter(function (s) { return s.plug; }).length, autos: f.reduce(function (a, s) { return a + s.autoOn; }, 0) }; };

  // Rules. The switches that live on the other boards, gathered: each one is read and written in the same place of the shared store as on its own board.
  // group, id, title, note, the board it lives on, how it is read. kind cfg: a setting of the store (D.cfg); kind key: a shared key that holds a map of switches.
  D.RULE_SRC = [
    ['Orders', 'autoCapture', 'Take the money when the order is placed', 'Settings', { cfg: 'autoCapture', d: true }], ['Orders', 'autoCancel', 'Cancel an order that is not paid', 'Settings', { cfg: 'autoCancel', d: true }],
    ['Orders', 'autoArchive', 'Archive an order 30 days after delivery', 'Settings', { cfg: 'autoArchive', d: true }], ['Orders', 'invoice', 'Make an invoice for every paid order', 'Settings', { cfg: 'invoice', d: 'notKiln' }],
    ['Stock', 'holdCart', 'Hold stock while the buyer pays', 'Settings', { cfg: 'holdCart', d: true }], ['Stock', 'backorder', 'Sell what is not on the shelf', 'Settings', { cfg: 'backorder', d: false }],
    ['Stock', 'hideOut', 'Hide a product that is sold out', 'Settings', { cfg: 'hideOut', d: false }], ['Stock', 'lowWarn', 'Warn the team when stock runs low', 'Settings', { cfg: 'lowWarn', d: true }],
    ['Sending', 'mail', 'Email the tracking link', 'Fulfilment', { key: 'shipRules', d: true }], ['Sending', 'slip', 'Print the packing slip with the label', 'Fulfilment', { key: 'shipRules', d: true }], ['Sending', 'sign', 'Ask for a signature on a costly parcel', 'Fulfilment', { key: 'shipRules', d: false }],
    ['Carts', 'r1', 'Remind a buyer 1 hour after a cart is left', 'Carts', { key: 'cartRules', d: true }], ['Carts', 'r2', 'Remind again after 24 hours, with a code', 'Carts', { key: 'cartRules', d: true }], ['Carts', 'r3', 'Remind a last time after 3 days', 'Carts', { key: 'cartRules', d: false }],
    ['Returns', 'restock', 'Put a returned item back on the shelf', 'Returns', { key: 'retRules', d: true }], ['Returns', 'auto', 'Accept a return that fits the rules by itself', 'Returns', { key: 'retRules', d: false }]];
  D.builtRules = function (S, sid) { S = S || {}; return D.RULE_SRC.map(function (r) { var how = r[4]; var d = how.d === 'notKiln' ? sid !== 'kiln' : how.d; var own = how.key ? (S[how.key + '@' + sid] || S[how.key] || {}) : {}; /* a switch kept as key@store: each store has its own */ var v = how.cfg ? D.cfg(S, sid, how.cfg, d) : (own[r[1]] === undefined ? d : own[r[1]]);
      var rm = (r[1] === 'r1' || r[1] === 'r2') && D.remindNow ? D.remindNow({ cRemind: S['cRemind@' + sid] || S.cRemind }) : null; /* the reminder times are set on Abandoned carts */ var title = !rm ? r[2] : (r[1] === 'r1' ? 'Remind a buyer ' + rm.firstT.replace(/^After /, '').replace(/^a /, '1 ') + ' after a cart is left' : 'Remind again ' + rm.secondT.toLowerCase() + (rm.code ? ', with a code' : ''));
      return { group: r[0], id: r[1], t: title, file: r[3], on: !!v, cfg: how.cfg || '', key: how.key ? how.key + '@' + sid : '', perStore: true, shared: false, auto: r[0] === 'Carts', step: D.ruleStep(r[1]) }; }); };
  // Who may change a built-in rule: every built-in rule belongs to one store and its admin changes it; only in All stores it is locked (open one store). '' when this person may.
  D.ruleLock = function (r, master) { return r.shared ? 'Each store has its own. Open one store to change it.' : ''; };
  // A custom rule: when something happens, if the conditions hold, then do. Made on the Rules board; the "then" runs as a workflow of Mishka Automation.
  // id, name, when (an event of D.EVENTS_OUT), if [[what, how, value]], then [text], on, times it ran in 30 days, minutes since it last ran
  D.RULES = {
    kiln: [['big', 'Check a large order by hand', 'order.paid', [['Order total', 'is over', 150]], ['Hold the order', 'Tell the team in the notification centre'], true, 7, 190], ['wholesale', 'No cash on delivery for a first order', 'order.placed', [['Buyer', 'has no order yet', '']], ['Hide the way to pay Cash on delivery'], true, 41, 35],
      ['fragile', 'Double box for anything fragile', 'order.paid', [['A product', 'is tagged', 'fragile']], ['Add the note "double box" to the packing slip'], true, 58, 22], ['late', 'Say sorry for a late parcel', 'order.shipped', [['Days on the road', 'is over', 6]], ['Email the buyer', 'Add the code SORRY10 to the email'], false, 0, 0]],
    matcha: [['fresh', 'Ship tea the same day', 'order.paid', [['A product', 'is in the collection', 'Fresh matcha']], ['Put the order first in the list to pack'], true, 23, 64], ['gift', 'Wrap a gift', 'order.paid', [['Order', 'has a note', '']], ['Add the note "wrap as a gift" to the packing slip'], true, 9, 310]],
    dar: [['cod', 'Call before sending a cash order', 'order.placed', [['Way to pay', 'is', 'Cash on delivery'], ['Order total', 'is over', 150]], ['Hold the order', 'Add a task for the support team'], true, 12, 85], ['roast', 'Roast to order', 'order.paid', [['A product', 'is tagged', 'roast to order']], ['Tell the roastery', 'Move the delivery promise by 1 day'], true, 31, 48],
      ['vip', 'Thank a returning buyer', 'order.delivered', [['Orders of the buyer', 'is over', 4]], ['Email the buyer a thank you with a code'], true, 6, 1440]] };
  // What a rule of the store can do, for the form of a rule: the usual steps, hiding a way to pay, and the steps the rules of the store already use, so each of them opens in the form as it is.
  D.ruleDo = function (sid) { var out = D.RULE_DO.concat(['Hide the way to pay Cash on delivery']); (D.RULES[sid] || []).forEach(function (r) { r[4].forEach(function (t) { if (out.indexOf(t) < 0) { out.push(t); } }); }); return out; };
  D.rulesNow = function (S, sid) { S = S || {}; var ch = S.rule || {}; return D.RULES[sid].concat((S.newRules || {})[sid] || []).filter(function (r) { return !(ch[sid + ':' + r[0]] || {}).gone; }).map(function (r) { var x = ch[sid + ':' + r[0]] || {};
      return { id: r[0], name: x.name || r[1], when: x.when || r[2], ifs: x.ifs || r[3], then: x.then || r[4], on: x.on === undefined ? r[5] : !!x.on, ran: r[6], last: r[7], store: sid, made: !!r[8] }; }); };
  // A rule counts as on only when it really runs: the cart reminders and the rules of your own run as workflows of Mishka Automation, so with the plugin off in the store they wait.
  // waits: switched on, but waiting for the plugin. Rules, Settings and the plugin board read this.
  D.ruleSum = function (S, sid) { var b = D.builtRules(S, sid); var c = D.rulesNow(S, sid); var auto = D.plugOn(S, sid, 'automation'); var runs = function (r) { return r.on && (auto || !(r.auto || r.ifs)); };
    var bOn = b.filter(runs).length; var cOn = c.filter(runs).length;
    return { built: b.length, builtOn: bOn, custom: c.length, customOn: cOn, on: bOn + cOn, all: b.length + c.length, auto: auto, waits: b.concat(c).filter(function (r) { return r.on && !runs(r); }).length }; };

  // Segments: a saved group of buyers, described by conditions. The size is counted from the same buyers as the Customers board, so it moves when they do.
  // A condition is [field, how, value]. Fields: n (orders), spent, avg, days (since the last order), group (best, back, fresh, risk, none), tag, mail (agreed to email), guest.
  D.SEG_FIELDS = [['n', 'Orders', 'num'], ['spent', 'Money spent', 'money'], ['avg', 'Average order', 'money'], ['days', 'Days since the last order', 'num'], ['group', 'Group', 'pick'], ['tag', 'Tag', 'text'], ['mail', 'Agreed to email', 'bool'], ['guest', 'Bought as a guest', 'bool']];
  D.SEG_HOW = { over: 'is over', under: 'is under', is: 'is', not: 'is not', has: 'has' };
  D.SEG_GROUPS = { best: 'Best buyers', back: 'Returning', fresh: 'New', risk: 'At risk', none: 'No order yet' }; // the words of Customers
  D.SEG_GROUP_RULE = { best: '7 orders or more', back: '2 orders or more', fresh: '1 order so far', risk: '2 or more, none for 45 days', none: 'Signed up only' }; // how Commerce puts a buyer in a group: Customers and Segments
  // id, name, what it is for, conditions, the stores it is made for ('*' is every store). Where a segment is used is read from the records that name it (D.segUses).
  D.SEGS = [['vip', 'Best buyers', 'Seven orders or more. Thank them first.', [['group', 'is', 'best']], '*', []],
    ['risk', 'Slipping away', 'Bought twice or more, then nothing for 45 days.', [['group', 'is', 'risk']], '*', []],
    ['once', 'Bought once', 'One order so far. The second one is the hardest.', [['n', 'is', 1]], '*', []],
    ['news', 'Wants email, has not bought', 'Agreed to email and has no order yet.', [['mail', 'is', true], ['n', 'is', 0]], '*', []],
    ['quiet', 'Buys, wants no email', 'Two orders or more, and said no to marketing email.', [['n', 'over', 1], ['mail', 'is', false]], '*', []],
    ['studio', 'Studios and shops', 'Tagged Studio: they buy for a place, not for a home.', [['tag', 'has', 'Studio']], 'kiln', []],
    ['club', 'Tea club', 'Tagged Tea club: a box every month.', [['tag', 'has', 'Tea club']], 'matcha', []],
    ['cafe', 'Cafes', 'Tagged Cafe: they order by the kilo.', [['tag', 'has', 'Cafe']], 'dar', []]];
  D.segMatch = function (row, conds) { var days = row.n ? row.last / 1440 : 99999; return conds.every(function (c) { if (c[0] === 'days' && !row.n) { return false; } // someone who never ordered has no last order to count from
      var v = c[0] === 'days' ? days : (c[0] === 'tag' ? row.tags : row[c[0]]);
      if (c[0] === 'tag') { var has = (v || []).some(function (t) { return String(t).toLowerCase() === String(c[2]).toLowerCase(); }); return c[1] === 'not' ? !has : has; }
      if (c[1] === 'over') { return Number(v) > Number(c[2]); } if (c[1] === 'under') { return Number(v) < Number(c[2]); } if (c[1] === 'not') { return v !== c[2]; } return v === c[2]; }); };
  D.segText = function (c, cur) { var f = D.SEG_FIELDS.filter(function (x) { return x[0] === c[0]; })[0] || [c[0], c[0], 'text']; var val = f[2] === 'money' ? D.fm(Number(c[2]) || 0, cur) : (f[2] === 'bool' ? (c[2] ? 'yes' : 'no') : (f[2] === 'pick' ? (D.SEG_GROUPS[c[2]] || c[2]) + (D.SEG_GROUP_RULE[c[2]] ? ' (' + D.SEG_GROUP_RULE[c[2]] + ')' : '') : String(c[2])));
    return f[1] + ' ' + (D.SEG_HOW[c[1]] || c[1]) + ' ' + val; };
  // Every segment with its buyers now. rows: D.custRows(sim, S). Changes live in seg {id: {name, gone}} and newSegs [[id, name, note, conds, store, []]].
  D.segsNow = function (sim, S, rows) { S = S || {}; rows = rows || D.buyersNow(sim, S); var ch = S.seg || {}; var total = rows.length;
    return D.SEGS.concat(S.newSegs || []).filter(function (g) { return !(ch[g[0]] || {}).gone && (g[4] === '*' || sim.ids.indexOf(g[4]) >= 0); }).map(function (g) { var x = ch[g[0]] || {}; var mine = rows.filter(function (r) { return (g[4] === '*' || r.store === g[4]) && D.segMatch(r, g[3]); });
      return { id: g[0], name: x.name || g[1], note: g[2], conds: g[3], store: g[4], uses: D.segUses(S, g[0], sim.ids), usesAll: D.segUses(S, g[0]), rows: mine, n: mine.length, share: total ? mine.length / total : 0, mail: mine.filter(function (r) { return r.mail; }).length, made: !!g[6] }; }); };
  // The records that use a segment: a discount only its buyers can use, a cart reminder that goes only to them. ids: the stores to look in (all when left out).
  // A discount names its segment in seg (a new one, or a change in disc {id: {seg}}); the sample ones are in D.SEG_DISC. A cart reminder in D.SEG_CART.
  D.SEG_DISC = { 'kiln-thanks': 'vip', 'matcha-thanks': 'vip', 'dar-thanks': 'vip', 'kiln-studio': 'studio' };
  D.SEG_CART = { r3: 'risk' };
  D.discSeg = function (d) { return d.seg !== undefined ? d.seg : (D.SEG_DISC[d.id] || ''); };
  D.segUses = function (S, id, ids) { S = S || {}; ids = ids || D.STORES.map(function (s) { return s.id; }); var ov = S.disc || {}; var out = [];
    ids.forEach(function (sid) { D.discBase(D.store(sid)).concat((S.newDiscs || []).filter(function (d) { return d.store === sid; })).forEach(function (d0) { var d = Object.assign({}, d0, ov[d0.id] || {}); if (d.deleted || D.discSeg(d) !== id) { return; }
      out.push({ board: 'Discounts', file: 'Discount', sel: { discount: d.id }, code: d.code || d.name, t: (d.code || d.name) + ' in ' + D.store(sid).name.replace(/\.$/, ''), n: d.name, store: sid }); }); });
    var cr = D.builtRules(S, ids[0]); Object.keys(D.SEG_CART).forEach(function (rid) { if (D.SEG_CART[rid] !== id) { return; } var r = cr.filter(function (x) { return x.id === rid; })[0];
      out.push({ board: 'Carts', file: 'Carts', sel: {}, code: 'The reminder after 3 days' + (r && r.on ? '' : ', off now'), t: 'The reminder after 3 days' + (r && r.on ? '' : ', off now'), n: r ? r.t : '', store: '*' }); });
    return out; };
  // A segment by its id, also one that is gone, for the boards that name it.
  D.segOf = function (S, id) { S = S || {}; var g = D.SEGS.concat(S.newSegs || []).filter(function (x) { return x[0] === id; })[0]; var x = (S.seg || {})[id] || {}; return !id ? null : { id: id, name: g ? (x.name || g[1]) : id, gone: !g || !!x.gone, store: g ? g[4] : '*' }; };
  D.segSum = function (sim, S) { var g = D.segsNow(sim, S); return { segs: g.length, used: g.filter(function (x) { return x.uses.length; }).length }; };
