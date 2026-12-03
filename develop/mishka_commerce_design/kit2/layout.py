"""The canvas layout and the map board.

  python3 layout.py fit      sets height= of each page from heights.json (after node check.mjs --only load)
  python3 layout.py map      writes pages/Map.page from FAMILIES (run before build.py)
  python3 layout.py canvas   writes ../project2/canvas.json from the built pages (run after build.py)

A row of LAYOUT is one step of the design plan, so a board that is added later never moves an older one.
"""
import datetime, json, pathlib, re, sys
import shapes

KIT = pathlib.Path(__file__).resolve().parent
ROOT = KIT.parent
TITLE = "Mishka Commerce admin"
LAYOUT = [
    [["Map"], ["Main", "Live"], ["Orders", "Order"]],
    [["Products", "Product", "ProductEdit"], ["Collections", "Collection"], ["Stock"]],
    [["Fulfilment", "Shipment"], ["Returns", "Return"], ["Carts", "Cart"], ["Customers", "Customer"], ["Discounts", "Discount"]],
    [["Shipping", "Zone"], ["Providers", "Provider"], ["Tax"], ["Payouts"], ["Kit"], ["Languages"], ["Emails"], ["Settings"]],
    [["Modules", "Module"], ["Flow"], ["Rules"], ["Fields"], ["Developers"], ["Segments"]],
    [["Stores", "Store"], ["Plan"], ["Mobile"]],
    [["MobSell"], ["MobCat"], ["MobBuy"], ["MobSet"], ["MobExt"]],
    [["Reports"]],
]
ORDER = [n for row in LAYOUT for fam in row for n in fam]
NUM = {n: i + 1 for i, n in enumerate(ORDER)}
STEP = {n: i + 1 for i, row in enumerate(LAYOUT) for fam in row for n in fam}
BUILT = {p.stem for p in (KIT / "pages").glob("*.page")} | {"Map"}
NAMES = {"Main": "Overview", "Live": "Live view", "Order": "One order", "Product": "One product", "ProductEdit": "Product editor", "Collection": "One collection", "Shipment": "One shipment", "Return": "One return", "Carts": "Abandoned carts", "Cart": "One cart",
         "Customer": "One customer", "Discount": "One discount", "Zone": "One shipping zone", "Providers": "Payments", "Provider": "One provider", "Kit": "Storefront", "Languages": "Languages and currencies", "Modules": "Extend: modules",
         "Module": "One module", "Flow": "Order flow", "Fields": "Custom fields", "Store": "One store", "Plan": "Plan and usage", "Mobile": "On a phone", "MobSell": "On a phone: selling", "MobCat": "On a phone: catalogue", "MobBuy": "On a phone: buyers and offers", "MobSet": "On a phone: set-up", "MobExt": "On a phone: extend and stores"}
name = lambda f: NAMES.get(f, f)

# entry, what it is, [menu children: (file, [opens: (file, what you press)])], [opens from the entry: (file, what you press, [further: (file, press)])]
FAMILIES = [
    ("Main", "The whole shop on one page, live: sales, buyers, money, shipping", [("Live", [("Order", "a line of the stream"), ("Fulfilment", "a box of the map")]), ("Reports", [("Tax", "the link under the tax table"), ("Payouts", "the link under the money table")])], [("Order", "a row of the live orders", []), ("Orders", "the sales of today, or the money tiles", []), ("Stock", "a line of the stock watch", []), ("Mobile", "Phone", [("MobSell", "Returns or Carts on the phone"), ("MobCat", "Stock on the phone"), ("MobBuy", "Segments on the phone"), ("MobSet", "More, then Shipping"), ("MobExt", "More, then Extend")])]),
    ("Orders", "Every order and its state", [("Fulfilment", [("Shipment", "a parcel")]), ("Returns", [("Return", "a row")]), ("Carts", [("Cart", "a row")])],
     [("Order", "a row", [("Customer", "the customer card"), ("Product", "a line of the items"), ("Shipment", "Follow the parcel"), ("Return", "the return banner")])]),
    ("Products", "What the store sells", [("Collections", [("Collection", "a card")]), ("Stock", [("Product", "a variant, then Open the product")])], [("Product", "a row", [("ProductEdit", "Edit product"), ("Orders", "its orders")]), ("ProductEdit", "New product", [])]),
    ("Customers", "Everyone who bought", [("Segments", [])], [("Customer", "a row", [("Order", "an order")])]),
    ("Discounts", "Coupons and automatic offers", [], [("Discount", "a row", [("Order", "an order that used it")])]),
    ("Shipping", "Zones, rates and carriers", [], [("Zone", "a zone", [])]),
    ("Providers", "How each store is paid", [("Tax", []), ("Payouts", [("Orders", "a payout, then the orders of these days")])], [("Provider", "a provider card", [])]),
    ("Kit", "Shop blocks for the page builder", [("Languages", []), ("Emails", [])], []),
    ("Modules", "Plugins, events and your own code", [("Flow", []), ("Rules", []), ("Fields", []), ("Developers", [])], [("Module", "a module card", [])]),
    ("Settings", "Rules of this store", [("Stores", [("Store", "a row")]), ("Plan", [])], []),
]
ROAD = [("ProductEdit", "Add a product and its variants"), ("Kit", "Put it on a page, in the page builder"), ("Order", "A buyer pays and the order arrives"), ("Fulfilment", "Pack it and ship it"), ("Shipment", "The parcel is followed to the door"), ("Payouts", "The money reaches the bank")]
# The plugin slots that are drawn so far: event of mishka_installer, the board, what a plugin adds there.
def read_slots():
    out = []
    for f in ORDER:
        p = KIT / "pages" / (f + ".page")
        if f == "Map" or not p.exists():
            continue
        evs = []
        text = p.read_text(encoding="utf-8")
        if f == "Mobile":  # the slot of the shared phone frame
            text += (KIT / "phone_tail.html").read_text(encoding="utf-8")
        for ev in re.findall(r'<(?:slot0?|plug) n="(commerce:[^"]+)"', text):
            if ev not in evs:
                evs.append(ev)
        if evs:
            out.append((f, evs))
    return out
MONO = "font-family: 'JetBrains Mono', monospace"


def box(f, press="", small=False):
    pad = "5px 8px" if small else "7px 10px"
    size = "11.5px" if small else "12.5px"
    if f in BUILT:
        lab = f'<span style="display: block; font-size: 10.5px; font-weight: 600; color: #6f6d68">press {press}</span>' if press else ""
        return (f'<a class="mk-card" href="{f}.dc.html" style="display: flex; align-items: center; gap: 8px; border-radius: 10px; border: 1px solid #ecebe6; background: #ffffff; padding: {pad}; text-decoration: none; color: inherit">'
                f'<span style="flex: 1 1 auto; min-width: 0"><span style="display: block; font-size: {size}; font-weight: 700; color: #17161a">{name(f)}</span>{lab}</span>'
                f'<span style="flex: none; min-width: 20px; box-sizing: border-box; border-radius: 6px; padding: 1px 5px; background: #17161a; color: #ffffff; {MONO}; font-size: 10px; font-weight: 600; text-align: center">{NUM[f]}</span></a>')
    lab = f'<span style="display: block; font-size: 10.5px; font-weight: 500; color: #a8a5a0">press {press}</span>' if press else ""
    return (f'<div style="display: flex; align-items: center; gap: 8px; border-radius: 10px; border: 1px dashed #dddbd4; background: #faf9f6; padding: {pad}">'
            f'<span style="flex: 1 1 auto; min-width: 0"><span style="display: block; font-size: {size}; font-weight: 600; color: #8a877f">{name(f)}</span>{lab}</span>'
            f'<span style="flex: none; border-radius: 6px; padding: 1px 6px; border: 1px solid #e4e2dc; color: #8a877f; {MONO}; font-size: 9.5px; font-weight: 600; white-space: nowrap">step {STEP[f]}</span></div>')


def branch(items):
    out = []
    for it in items:
        f, press = it[0], it[1]
        kids = it[2] if len(it) > 2 else []
        sub = ""
        if kids:
            sub = '<div style="margin: 5px 0 0 14px; padding-left: 10px; border-left: 2px solid #dcdaf7; display: flex; flex-direction: column; gap: 5px">' + "".join(box(k[0], k[1], True) for k in kids) + "</div>"
        out.append(f"<div>{box(f, press)}{sub}</div>")
    return "".join(out)


def write_map():
    cards = []
    for entry, what, menu, opens in FAMILIES:
        built = entry in BUILT
        menu_html = ""
        if menu:
            rows = []
            for f, kids in menu:
                rows.append('<div><div style="display: flex; align-items: center; gap: 7px"><span style="width: 5px; height: 5px; flex: none; border-radius: 50%; background: #5b57d6"></span><div style="flex: 1 1 auto">' + box(f) + "</div></div>"
                            + ('<div style="margin: 5px 0 0 19px; padding-left: 10px; border-left: 2px solid #dcdaf7; display: flex; flex-direction: column; gap: 5px">' + "".join(box(k[0], k[1], True) for k in kids) + "</div>" if kids else "") + "</div>")
            menu_html = '<div style="margin-top: 12px"><div style="font-size: 10px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.1em; color: #4f4bcc">Under it in the menu</div><div style="margin-top: 6px; display: flex; flex-direction: column; gap: 7px">' + "".join(rows) + "</div></div>"
        head_in = (f'<span style="flex: 1 1 auto"><span style="display: block; font-family: \'Space Grotesk\', sans-serif; font-size: 16px; font-weight: 600; color: {"#17161a" if built else "#8a877f"}">{name(entry)}</span><span style="display: block; font-size: 12px; font-weight: 500; color: #6f6d68">{what}</span></span>'
                   + (f'<span style="flex: none; border-radius: 7px; padding: 2px 7px; background: #5b57d6; color: #ffffff; {MONO}; font-size: 11px; font-weight: 600">{NUM[entry]}</span>' if built
                      else f'<span style="flex: none; border-radius: 7px; padding: 2px 8px; border: 1px solid #e4e2dc; color: #8a877f; {MONO}; font-size: 10.5px; font-weight: 600; white-space: nowrap">step {STEP[entry]}</span>'))
        head = (f'<a href="{entry}.dc.html" style="display: flex; align-items: center; gap: 10px; text-decoration: none; color: inherit">{head_in}</a>' if built else f'<div style="display: flex; align-items: center; gap: 10px">{head_in}</div>')
        cards.append(f'<section style="$card; padding: 16px; {"" if built else "background: #fcfbf9; border-style: dashed"}">' + head + menu_html
                     + ('<div style="margin-top: 12px"><div style="font-size: 10px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.1em; color: #6f6d68">Opens from it</div><div style="margin-top: 6px; display: flex; flex-direction: column; gap: 6px">' + branch(opens) + "</div></div>" if opens else "")
                     + "</section>")

    def road_box(i, f, t):
        built = f in BUILT
        tag = (f'<span style="width: 20px; height: 20px; flex: none; border-radius: 50%; background: #5b57d6; color: #ffffff; display: flex; align-items: center; justify-content: center; font-size: 10px; font-weight: 800">{i + 1}</span>' if built
               else f'<span style="width: 20px; height: 20px; flex: none; border-radius: 50%; border: 1px solid #dddbd4; color: #8a877f; box-sizing: border-box; display: flex; align-items: center; justify-content: center; font-size: 10px; font-weight: 800">{i + 1}</span>')
        inner = (f'<span style="display: flex; align-items: center; gap: 7px">{tag}<span style="font-size: 12.5px; font-weight: 700; color: {"#17161a" if built else "#8a877f"}">{name(f)}</span>'
                 + ("" if built else f'<span style="margin-left: auto; {MONO}; font-size: 9.5px; color: #8a877f; white-space: nowrap">step {STEP[f]}</span>') + "</span>"
                 f'<span style="display: block; margin-top: 4px; font-size: 11.5px; font-weight: 500; color: #6f6d68">{t}</span>')
        style = "flex: 1 1 0; min-width: 0; display: block; border-radius: 12px; padding: 10px 12px; text-decoration: none; color: inherit; "
        return (f'<a class="mk-card" href="{f}.dc.html" style="{style}border: 1px solid #ecebe6; background: #ffffff">{inner}</a>' if built else f'<div style="{style}border: 1px dashed #dddbd4; background: #faf9f6">{inner}</div>')
    road = "".join(road_box(i, f, t) + ('<span style="flex: none; align-self: center; color: #a8a5a0"><ic n="chevr" s="14" w="2"/></span>' if i < len(ROAD) - 1 else "") for i, (f, t) in enumerate(ROAD))
    SL = read_slots()
    chip = lambda ev: f'<span title="{ev}" style="border-radius: 6px; padding: 1px 6px; background: #f2f1fc; {MONO}; font-size: 10.5px; font-weight: 600; color: #4f4bcc; white-space: nowrap">{ev[len("commerce:"):]}</span>'
    slots = "".join(f'<a class="mk-card" href="{f}.dc.html" style="display: flex; align-items: flex-start; gap: 10px; border-radius: 10px; border: 1px solid #e4e2f7; background: #faf9ff; padding: 7px 10px; text-decoration: none; color: inherit">'
                    f'<span style="flex: none; width: 84px; font-size: 11.5px; font-weight: 700; color: #17161a">{name(f)}</span><span style="flex: 1 1 auto; min-width: 0; display: flex; flex-wrap: wrap; gap: 4px">{"".join(chip(e) for e in evs)}</span></a>' for f, evs in SL)
    nplaces = sum(len(e) for _, e in SL)  # a slot can be drawn on several boards: each one is a place
    nslots = len({e for _, evs in SL for e in evs})

    # Heights in pixels as drawn: the head of a card, a heading, a box with "press", a menu box, a small box.
    def size(fam):
        _, _, menu, opens = fam
        h = 70 + (30 + 40 * len(menu) + sum(49 * len(k) for _, k in menu) if menu else 0)
        return h + (30 + sum(55 + 49 * len(o[2]) for o in opens) if opens else 0)
    sizes = [size(f) for f in FAMILIES]
    # Every way to put the cards in three columns (cards keep their order in a column): take the one with the shortest tallest column.
    best = None
    for code in range(3 ** len(FAMILIES)):
        pick = [(code // 3 ** i) % 3 for i in range(len(FAMILIES))]
        hs = [sum(sz for sz, c in zip(sizes, pick) if c == k) for k in range(3)]
        score = (max(hs) - min(hs), pick)
        if best is None or score < best:
            best = score
    cols = [[card for card, c in zip(cards, best[1]) if c == k] for k in range(3)]
    grid = "".join('<div style="display: flex; flex-direction: column; gap: 14px">' + "".join(c) + "</div>" for c in cols)
    done = len([n for n in ORDER if n in BUILT])
    steps = "".join(f'<span style="display: inline-flex; align-items: center; gap: 6px; border-radius: 8px; padding: 4px 9px; border: 1px solid {"#cfe8da" if all(n in BUILT for fam in row for n in fam) else "#ecebe6"}; background: {"#edf7f1" if all(n in BUILT for fam in row for n in fam) else "#ffffff"}; font-size: 11.5px; font-weight: 700; color: {"#177a53" if all(n in BUILT for fam in row for n in fam) else "#5c5a54"}">Step {i + 1}<span style="font-weight: 500">{sum(len(fam) for fam in row)} boards</span></span>' for i, row in enumerate(LAYOUT))
    def shape_row(f):
        label, parts = shapes.SHAPES.get(f, ("Custom page", [("C", "A page of Commerce")]))
        inner = (f'<span style="flex: none; width: 104px; font-size: 11.5px; font-weight: 700; color: #17161a">{name(f)}</span>'
                 f'<span style="flex: 1 1 auto; min-width: 0; display: flex; flex-wrap: wrap; gap: 4px">{"".join(shapes.chip(k, t, True) for k, t in parts)}</span>')
        style = "display: flex; align-items: flex-start; gap: 10px; border-radius: 10px; border: 1px solid #ecebe6; background: #ffffff; padding: 7px 10px; text-decoration: none; color: inherit"
        return f'<a class="mk-card" href="{f}.dc.html" style="{style}">{inner}</a>' if f in BUILT else f'<div style="{style}; border-style: dashed">{inner}</div>'
    legend = "".join(f'<span style="display: inline-flex; align-items: center; gap: 6px">{shapes.chip(k)}<span style="$sub; font-size: 11.5px">{shapes.KINDS[k][3]}</span></span>' for k in "TFCU")
    upstream = "".join(f'<div style="border-radius: 10px; border: 1px solid #f6d5d9; background: #fffafa; padding: 8px 10px"><div style="font-size: 12.5px; font-weight: 700; color: #17161a">{a}</div><div style="$sub; font-size: 11.5px">{b}</div></div>' for a, b in shapes.UPSTREAM)
    gervaz = (f'<section style="$card; padding: 16px"><div style="display: flex; align-items: center; gap: 12px"><span style="width: 36px; height: 36px; $tile; background: #e9f2ff; color: #1f5fbf"><ic n="grid" s="17"/></span><span style="flex: 1 1 auto"><span style="display: block; font-family: \'Space Grotesk\', sans-serif; font-size: 15px; font-weight: 600; color: #17161a">Every board is built with mishka_gervaz</span>'
              f'<span style="display: block; $sub">The admin library of Mishka gives the tables and the forms. Each board says here which shape it takes; the dark bar of a board says it too. What is not in gervaz yet is added to gervaz, not written twice.</span></span></div>'
              f'<div style="margin-top: 10px; display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 6px 14px">{legend}</div>'
              f'<div style="margin-top: 12px; display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 6px">{"".join(shape_row(f) for f in ORDER if f != "Map")}</div>'
              f'<div style="margin-top: 14px; font-size: 10px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.1em; color: #b3261e">Goes into gervaz for this design</div>'
              f'<div style="margin-top: 6px; display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 6px">{upstream}</div></section>')
    page = f"""@@meta
title=Map: how the pages connect
height=2590
tab=overview
shell=bare
@@main
<div style="min-height: 2230px; box-sizing: border-box; padding: 40px 48px; background: #f6f5f2; font-family: Manrope, ui-sans-serif, system-ui, sans-serif; color: #1b1a18; font-size: 13px; line-height: 1.45; display: flex; flex-direction: column; gap: 18px">
<div style="display: flex; flex-wrap: wrap; align-items: flex-end; justify-content: space-between; gap: 16px"><div><div style="font-size: 11px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.1em; color: #4f4bcc">Mishka Commerce · the map</div><h1 style="margin: 6px 0 0; font-family: Newsreader, serif; font-size: 32px; font-weight: 500; line-height: 1.1; color: #17161a">How the pages connect</h1><div style="margin-top: 8px; max-width: 760px; font-size: 13.5px; font-weight: 500; color: #5c5a54">The admin of a shop that lives inside Mishka CMS: one install, many stores, each with its own payments. {done} of {len(ORDER)} boards are drawn. Every drawn box opens its board; a dashed box is planned and shows its step.</div></div>
<div style="display: flex; flex-wrap: wrap; gap: 6px; max-width: 520px; justify-content: flex-end">{steps}</div></div>
<div style="display: flex; flex-wrap: wrap; align-items: center; gap: 12px 18px; $sub"><span style="display: inline-flex; align-items: center; gap: 6px"><span style="border-radius: 6px; padding: 1px 6px; background: #5b57d6; color: #ffffff; {MONO}; font-size: 10px">2</span>an entry of the menu, drawn</span>
<span style="display: inline-flex; align-items: center; gap: 6px"><span style="border-radius: 6px; padding: 1px 6px; background: #17161a; color: #ffffff; {MONO}; font-size: 10px">4</span>a board that opens from another</span>
<span style="display: inline-flex; align-items: center; gap: 6px"><span style="border-radius: 6px; padding: 1px 6px; border: 1px dashed #c9c6be; color: #8a877f; {MONO}; font-size: 10px">step 4</span>planned, the step it comes in</span>
<span style="display: inline-flex; align-items: center; gap: 6px"><span style="border-radius: 6px; padding: 1px 6px; background: #faf9ff; border: 1px solid #e4e2f7; color: #4f4bcc; {MONO}; font-size: 10px">commerce:…</span>a plugin slot: an event of mishka_installer</span></div>
<section style="$card; padding: 16px"><div style="font-family: 'Space Grotesk', sans-serif; font-size: 15px; font-weight: 600; color: #17161a">One order, from start to finish</div><div style="margin-top: 10px; display: flex; gap: 8px">{road}</div></section>
<div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 14px; align-items: start">{grid}</div>
<section style="$card; padding: 16px"><div style="display: flex; align-items: center; gap: 10px"><span style="width: 34px; height: 34px; $tile; background: #f2f1fc; color: #4f4bcc"><ic n="puzzle" s="17"/></span><span><span style="display: block; font-family: 'Space Grotesk', sans-serif; font-size: 15px; font-weight: 600; color: #17161a">{nslots} plugin slots, drawn in {nplaces} places</span><span style="display: block; $sub">Every part of Commerce is a plugin of mishka_installer. A slot is an event a plugin answers to add its own piece. Turn on "Plugin slots: Shown" in the dark bar of a board to see them outlined.</span></span></div>
<div style="margin-top: 12px; display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 6px">{slots}</div></section>
{gervaz}
<section style="$card; padding: 16px"><div style="font-family: 'Space Grotesk', sans-serif; font-size: 15px; font-weight: 600; color: #17161a">The dark bar on every board</div><div style="margin-top: 4px; $sub">It belongs to the design, not to the admin. Its three switches change every board at once.</div>
<div style="margin-top: 10px; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 8px">
<div style="$soft; padding: 9px 11px"><div style="font-size: 12.5px; font-weight: 700; color: #17161a">Hosting: Self-hosted or Mishka Cloud</div><div style="$sub; font-size: 11.5px">The same pages on your own server and as a hosted store. Cloud adds the plan, the limits and the platform fee.</div></div>
<div style="$soft; padding: 9px 11px"><div style="font-size: 12.5px; font-weight: 700; color: #17161a">Signed in as: Master or Store admin</div><div style="$sub; font-size: 11.5px">A master sees one store or all of them. A store admin has one store and no store switch.</div></div>
<div style="$soft; padding: 9px 11px"><div style="font-size: 12.5px; font-weight: 700; color: #17161a">Plugin slots: Hidden or Shown</div><div style="$sub; font-size: 11.5px">Shown outlines every place a plugin can add to, with the name of its event.</div></div>
</div></section>
<a class="mk-card" href="Main.dc.html" style="$card; display: flex; align-items: center; gap: 12px; padding: 14px 16px; text-decoration: none; color: inherit"><span style="width: 36px; height: 36px; $tile; background: #edf7f1; color: #177a53"><ic n="store" s="17"/></span><span style="flex: 1 1 auto"><span style="display: block; font-size: 13.5px; font-weight: 700; color: #17161a">Three sample stores share one install</span><span style="display: block; $sub">Kiln &amp; Co. sells ceramics in USD, 抹茶堂 Matcha-dō sells tea in JPY with tax in the prices, دار البن Dar Al-Bunn roasts coffee in AED and reads right to left. Switch the store in the header of any board: every number follows.</span></span><ic n="chevr" s="15"/></a>
</div>
@@js
    return {{}};
"""
    (KIT / "pages" / "Map.page").write_text(page)
    print("Map.page written,", done, "of", len(ORDER), "boards drawn")


def write_canvas():
    metas = json.loads((KIT / "metas.json").read_text())
    path = ROOT / "project2" / "canvas.json"
    old = json.loads(path.read_text()) if path.exists() else {"v": 3, "createdOnFiles": {"v": 1, "at": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")}, "title": TITLE, "launch": {"view": "canvas"}, "pages": [], "notes": {}, "designSystems": []}
    out = {k: old[k] for k in ("v", "createdOnFiles", "title", "launch", "pages", "notes", "designSystems") if k in old}
    out["boards"] = {}
    missing = [n for n in ORDER if n not in metas]
    y = 0
    for row in LAYOUT:
        x = row_h = 0
        for fam in row:
            placed = False
            for n in fam:
                if n not in metas:
                    continue
                h = int(metas[n]["height"])
                title = metas[n].get("title", n)
                out["boards"][f"{n}.dc.html"] = {"x": x, "y": y, "w": 1440, "h": h, "title": f"{NUM[n]} · {title}", "expand": "fill", "is_interactive": True}
                x += 1440 + 70
                row_h = max(row_h, h)
                placed = True
            if placed:
                x += 170
        if row_h:
            y += row_h + 280
    # A board that was added later must not move the others: every board that was already placed keeps its x and y.
    for k, b in out["boards"].items():
        if k in old.get("boards", {}):
            b["x"], b["y"] = old["boards"][k]["x"], old["boards"][k]["y"]
    out["order"] = [f"{n}.dc.html" for n in ORDER if n in metas]
    path.write_text(json.dumps(out, separators=(",", ":"), ensure_ascii=False) + "\n")
    print("canvas.json:", len(out["boards"]), "boards; not built yet:", len(missing))


def fit_heights():
    """Sets `height=` of every page from heights.json (written by `node check.mjs --only load`): the tallest the board gets in any store or mode."""
    import json, math, os, re
    here = os.path.dirname(os.path.abspath(__file__))
    tall = json.load(open(os.path.join(here, "heights.json")))
    for name, real in sorted(tall.items()):
        path = os.path.join(here, "pages", name + ".page")
        if name == "Map":  # the Map is written by this file: its height is the constant in write_map
            me = os.path.abspath(__file__); src = open(me, encoding="utf-8").read(); m = re.search(r"^height=(\d+)$", src, re.M)
            want = int(math.ceil((real + 20) / 10.0)) * 10
            if m and (real > int(m.group(1)) - 8 or int(m.group(1)) > real + 140):
                open(me, "w", encoding="utf-8").write(src[:m.start()] + "height=%d" % want + src[m.end():]); print("%-12s %s -> %d (tallest %d); run layout.py map again" % (name, m.group(1), want, real))
            continue
        if not os.path.exists(path):
            continue
        src = open(path, encoding="utf-8").read()
        m = re.search(r"^height=(\d+)$", src, re.M)
        if not m:
            continue
        now = int(m.group(1)); want = max(900, int(math.ceil((real + 20) / 10.0)) * 10)
        if real > now:  # the check measures max(content, frame): equal means the content fits, so only a taller content moves the frame
            open(path, "w", encoding="utf-8").write(src[:m.start()] + "height=%d" % want + src[m.end():])
            print("%-12s %d -> %d (tallest %d)" % (name, now, want, real))


if __name__ == "__main__":
    {"map": write_map, "canvas": write_canvas, "fit": fit_heights}[sys.argv[1]]()
