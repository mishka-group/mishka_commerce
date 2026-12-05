"""Assemble the pages of the Mishka Commerce canvas (kit 2).

Usage: python3 build.py [--only Name ...]

pages/<Name>.page holds one page: @@meta, @@head, @@actions, @@main, @@js and, when needed, @@style and @@h1.
shell.html is the admin chrome with the overlays (form, drawer, confirm, toasts), runtime.js the shared
behaviour (clock, shared store, menu, forms), data.js plus data/*.js the one sample world.
Output: ../project2/<Name>.dc.html and ../preview/app.html (every page in one file, for local checks).
"""
import json, pathlib, re, sys
import shapes

KIT = pathlib.Path(__file__).resolve().parent
ROOT = KIT.parent
OUT = ROOT / "project2"
ICONS = json.loads((KIT / "icons.json").read_text())
MACROS = json.loads((KIT / "macros.json").read_text())
PHONE_HEAD = (KIT / "phone_head.html").read_text()
PHONE_TAIL = (KIT / "phone_tail.html").read_text()
PHONE_BOARDS = '<section style="$card; padding: 20px"><h2 style="$h2">The phone, board by board</h2><div style="margin-top: 3px; $sub">One phone app, drawn on several boards. A press that leads to a screen of another board goes on there.</div><div style="margin-top: 12px; display: flex; flex-direction: column; gap: 8px"><sc-for list="{{pboards}}" as="b" hint-placeholder-count="6"><div style="display: flex; align-items: center; gap: 11px; border-radius: 12px; border: 1px solid {{b.bd}}; background: {{b.bg}}; padding: 10px 13px"><span style="width: 22px; height: 22px; flex: none; border-radius: 50%; background: #17161a; color: #ffffff; display: flex; align-items: center; justify-content: center; font-size: 10.5px; font-weight: 800">{{b.no}}</span><span style="flex: 1 1 auto; min-width: 0"><span style="display: block; font-size: 12.5px; font-weight: 700; color: #17161a">{{b.t}}</span><span style="display: block; $sub; font-size: 11.5px; line-height: 1.45">{{b.n}}</span></span><sc-if value="{{b.isLink}}" hint-placeholder-val="{{true}}"><a href="{{b.href}}" onClick="{{b.go}}" style="$more">Open</a></sc-if><sc-if value="{{b.isHere}}" hint-placeholder-val="{{false}}"><span style="$pill; background: #e7e6fb; color: #4f4bcc">This board</span></sc-if><sc-if value="{{b.isSoon}}" hint-placeholder-val="{{false}}"><span style="$pill; background: #f2f1ec; color: #6f6d68">Not drawn yet</span></sc-if></div></sc-for></div></section>'
MACROS.update({
    "$skel": "border-radius: 7px; background: linear-gradient(90deg,#efeeea 0,#f8f7f4 50%,#efeeea 100%); background-size: 480px 100%; animation: mk-shimmer 1.2s linear infinite",
    "$runbar": "background-image: repeating-linear-gradient(45deg, rgba(255,255,255,0.28) 0, rgba(255,255,255,0.28) 6px, transparent 6px, transparent 12px); background-size: 24px 24px; animation: mk-stripes .9s linear infinite",
    "$utab": "display: inline-flex; align-items: center; gap: 7px; border: none; background: transparent; padding: 10px 13px 11px; font-size: 13px; cursor: pointer",
    "$empty": "display: flex; flex-direction: column; align-items: center; text-align: center; gap: 6px; padding: 38px 20px",
})
MENU = [
    # key, label, file, count key, hot, pages under it [key, label, file, step, master only], step
    ["overview", "Overview", "Main", "", False, [["live", "Live view", "Live", 1, False], ["reports", "Reports", "Reports", 1, False]], 1],
    ["orders", "Orders", "Orders", "toShip", True, [["fulfil", "Fulfilment", "Fulfilment", 3, False], ["returns", "Returns", "Returns", 3, False], ["carts", "Abandoned carts", "Carts", 3, False]], 1],
    ["products", "Products", "Products", "products", False, [["collections", "Collections", "Collections", 2, False], ["stock", "Stock", "Stock", 2, False]], 2],
    ["customers", "Customers", "Customers", "", False, [["segments", "Segments", "Segments", 5, False]], 3],
    ["discounts", "Discounts", "Discounts", "", False, [], 3],
    ["shipping", "Shipping", "Shipping", "", False, [], 4],
    ["payments", "Payments", "Providers", "", False, [["tax", "Tax", "Tax", 4, False], ["payouts", "Payouts", "Payouts", 4, False]], 4],
    ["storefront", "Storefront", "Kit", "", False, [["languages", "Languages and currencies", "Languages", 4, False], ["emails", "Emails", "Emails", 4, False]], 4],
    ["extend", "Extend", "Modules", "", False, [["flow", "Order flow", "Flow", 5, False], ["rules", "Rules", "Rules", 5, False], ["fields", "Custom fields", "Fields", 5, False], ["developers", "Developers", "Developers", 5, False]], 5],
    ["settings", "Settings", "Settings", "", False, [["stores", "Stores", "Stores", 6, True], ["plan", "Plan and usage", "Plan", 6, False]], 4],
]
# Settings a store keeps for itself (saved as <key>@<store>), not shared by every store.
PER_STORE = ["cartRules", "shipRules", "retRules", "cRemind"]
PER_STORE_JS = "[" + ", ".join(f"'{k}'" for k in PER_STORE) + "]"
BUILT = sorted(p.stem for p in (KIT / "pages").glob("*.page"))
# A plugin slot: a place of a page where a plugin of mishka_installer adds its own piece. "Show plugin slots" in the design bar outlines them.
SLOT_TAG = ('<sc-if value="{{sh.slotOn}}" hint-placeholder-val="{{false}}"><span style="position: absolute; %(pos)s; z-index: 2; display: inline-flex; align-items: center; gap: 5px; border-radius: 6px; padding: 1px 7px; background: #5b57d6; color: #ffffff; font-family: \'JetBrains Mono\', monospace; font-size: 9.5px; font-weight: 600; white-space: nowrap; animation: mk-fade .2s"><ic n="puzzle" s="10" w="2"/>%(n)s</span></sc-if>')
SLOT = '<div style="position: relative; border-radius: %(r)spx; outline: {{sh.slotOl}}; outline-offset: 4px">' + SLOT_TAG + '%(inner)s</div>'
SLOT0 = ('<sc-if value="{{sh.slotOn}}" hint-placeholder-val="{{false}}"><div style="position: relative; border-radius: 12px; border: 1.5px dashed #8b87ea; background: #faf9ff; padding: 12px 14px 10px; font-size: 11.5px; font-weight: 600; color: #4f4bcc; animation: mk-fade .2s">'
         '<span style="position: absolute; left: 10px; top: -9px; display: inline-flex; align-items: center; gap: 5px; border-radius: 6px; padding: 1px 7px; background: #5b57d6; color: #ffffff; font-family: \'JetBrains Mono\', monospace; font-size: 9.5px; font-weight: 600; white-space: nowrap"><ic n="puzzle" s="10" w="2"/>%(n)s</span>Empty slot. A plugin can add %(what)s.</div></sc-if>')
def slot_html(m):
    # a="r" hangs the name tag on the right edge, v="b" under the slot: for slots at the edge of a clipped box
    a = dict({'r': '16', 'a': 'l', 'v': 't'}, **dict(re.findall(r'(\w+)="([^"]*)"', m.group(1))))
    a['pos'] = ('right: 10px' if a['a'] == 'r' else 'left: 10px') + '; ' + ('bottom: -9px' if a['v'] == 'b' else 'top: -9px')
    return SLOT % dict(a, inner=m.group(2))


PLUG = '<span title="Added by the plugin %(n)s" style="display: inline-flex; align-items: center; gap: 5px; border-radius: 7px; padding: 2px 7px; border: 1px solid #e4e2f7; background: #f8f7fe; color: #4f4bcc; font-size: 10px; font-weight: 700; white-space: nowrap"><ic n="puzzle" s="11" w="1.9"/>%(n)s</span>'
SVG = '<svg width="{s}" height="{s}" viewBox="0 0 24 24" aria-hidden="true" style="fill: none; stroke: currentColor; stroke-width: {w}; stroke-linecap: round; stroke-linejoin: round; flex: none"><path d="{d}"></path></svg>'
SEG = ('<div style="$seg"><sc-for list="{{%s}}" as="s" hint-placeholder-count="3"><button type="button" onClick="{{s.pick}}" aria-pressed="{{s.on}}" style="border: none; cursor: pointer; border-radius: 7px; padding: 0 12px; height: 28px; background: {{s.bg}}; color: {{s.fg}}; font-size: 11.5px; font-weight: 700; white-space: nowrap; display: flex; align-items: center; gap: 6px; box-shadow: {{s.sh}}; transition: background .15s">{{s.label}}'
       '<sc-if value="{{s.hasN}}" hint-placeholder-val="{{false}}"><span style="border-radius: 20px; padding: 0 6px; background: {{s.nBg}}; color: {{s.nFg}}; font-size: 10px; font-weight: 800">{{s.n}}</span></sc-if></button></sc-for></div>')
UTABS = ('<div role="tablist" style="display: flex; flex-wrap: wrap; gap: 2px; border-bottom: 1px solid #ecebe6"><sc-for list="{{%s}}" as="s" hint-placeholder-count="5"><button type="button" role="tab" aria-selected="{{s.on}}" onClick="{{s.pick}}" style="$utab; border-bottom: 2px solid {{s.line}}; margin-bottom: -1px; font-weight: {{s.fw}}; color: {{s.fg}}">{{s.label}}'
         '<sc-if value="{{s.hasN}}" hint-placeholder-val="{{false}}"><span style="border-radius: 20px; padding: 0 7px; background: {{s.nBg}}; color: {{s.nFg}}; font-size: 10.5px; font-weight: 800">{{s.n}}</span></sc-if></button></sc-for></div>')

PILL = '<span style="$pill; background: {{%(x)s.bg}}; color: {{%(x)s.fg}}"><span style="width: 6px; height: 6px; border-radius: 50%%; background: {{%(x)s.dot}}"></span>{{%(x)s.label}}</span>'
STATS = ('<div style="display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 14px"><sc-for list="{{%s}}" as="s" hint-placeholder-count="4"><div style="$card; padding: 14px 16px; display: flex; align-items: center; gap: 12px"><span style="width: 38px; height: 38px; $tile; background: {{s.tile}}; color: {{s.ink}}"><svg width="18" height="18" viewBox="0 0 24 24" aria-hidden="true" style="fill: none; stroke: currentColor; stroke-width: 1.7; stroke-linecap: round; stroke-linejoin: round"><path d="{{s.icon}}"></path></svg></span>'
         '<div style="min-width: 0"><div style="$lbl">{{s.k}}</div><div style="$num; font-size: 20px; height: 26px; overflow: hidden"><tick v="s.v" e="s.even" o="s.odd"/></div><div style="$sub; font-size: 11px">{{s.n}}</div></div></div></sc-for></div>')
EMPTY = ('<sc-if value="{{%(x)s.show}}" hint-placeholder-val="{{false}}"><div style="$empty"><span style="width: 44px; height: 44px; $tile; border-radius: 13px; background: #f2f1ec; color: #5c5a54"><ic n="search" s="20"/></span><div style="font-family: \'Space Grotesk\', sans-serif; font-size: 16px; font-weight: 600; color: #17161a">{{%(x)s.title}}</div><div style="$sub; max-width: 440px">{{%(x)s.text}}</div><button type="button" class="mk-b2" onClick="{{%(x)s.clear}}" style="$btn2; margin-top: 6px">{{%(x)s.btn}}</button></div></sc-if>')
SEARCH = ('<div style="position: relative; flex: 1 1 200px; max-width: %(w)spx"><input type="text" class="mk-in" value="{{%(v)s}}" onChange="{{%(set)s}}" placeholder="%(ph)s" aria-label="%(ph)s" style="$in; height: 36px; padding-left: 32px; font-size: 12px"><span style="position: absolute; left: 10px; top: 11px; color: #6f6d68; display: flex"><ic n="search" s="14"/></span></div>')
KV = ('<div style="display: flex; flex-direction: column"><sc-for list="{{%s}}" as="r" hint-placeholder-count="5"><div style="display: flex; align-items: baseline; justify-content: space-between; gap: 14px; padding: 8px 0; border-bottom: 1px solid #f0efea"><span style="$sub">{{r.k}}</span><span style="font-size: 12.5px; font-weight: 700; color: {{r.fg}}; font-family: {{r.ff}}; text-align: right; overflow-wrap: anywhere">{{r.v}}</span></div></sc-for></div>')
BARS = ('<div style="display: flex; align-items: flex-end; gap: %(gap)spx; height: %(h)spx"><sc-for list="{{%(x)s}}" as="b" hint-placeholder-count="12"><span title="{{b.tip}}" style="flex: 1 1 0; min-width: 0; height: {{b.h}}; border-radius: 4px 4px 2px 2px; background: {{b.bg}}; transition: height .4s"></span></sc-for></div>')
AV = '<span title="{{%(x)s.name}}" style="$av; width: %(s)spx; height: %(s)spx; font-size: %(f)spx; background: {{%(x)s.bg}}; color: {{%(x)s.fg}}">{{%(x)s.i}}</span>'
SKEL = ('<sc-if value="{{%s}}" hint-placeholder-val="{{false}}"><div style="padding: 6px 20px 14px; display: flex; flex-direction: column; gap: 10px"><span style="height: 34px; $skel"></span><span style="height: 34px; width: 92%%; $skel"></span><span style="height: 34px; width: 96%%; $skel"></span><span style="height: 34px; width: 88%%; $skel"></span><span style="height: 34px; width: 94%%; $skel"></span></div></sc-if>')
FIELDS = ('<div style="display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 14px 16px"><sc-for list="{{%s}}" as="f" hint-placeholder-count="6"><div style="grid-column: {{f.col}}; min-width: 0">'
          '<sc-if value="{{f.isTitle}}" hint-placeholder-val="{{false}}"><div style="$cap; padding-top: 8px; border-top: 1px solid #f0efea">{{f.label}}</div></sc-if>'
          '<sc-if value="{{f.isInfo}}" hint-placeholder-val="{{false}}"><div style="$soft; padding: 10px 12px; font-size: 12px; font-weight: 600; color: #5c5a54">{{f.label}}</div></sc-if>'
          '<sc-if value="{{f.isInput}}" hint-placeholder-val="{{true}}"><label style="display: block"><span style="$lbl">{{f.label}}</span><span style="margin-top: 5px; display: flex; align-items: center; gap: 8px"><input type="{{f.type}}" class="mk-in" value="{{f.value}}" onChange="{{f.set}}" placeholder="{{f.ph}}" style="$in"><sc-if value="{{f.hasUnit}}" hint-placeholder-val="{{false}}"><span style="$sub; flex: none">{{f.unit}}</span></sc-if></span></label></sc-if>'
          '<sc-if value="{{f.isArea}}" hint-placeholder-val="{{false}}"><label style="display: block"><span style="$lbl">{{f.label}}</span><textarea class="mk-in" rows="{{f.rows}}" value="{{f.value}}" onChange="{{f.set}}" placeholder="{{f.ph}}" style="$in; margin-top: 5px; height: auto; padding: 10px 13px; line-height: 1.5; resize: vertical"></textarea></label></sc-if>'
          '<sc-if value="{{f.isSelect}}" hint-placeholder-val="{{false}}"><label style="display: block"><span style="$lbl">{{f.label}}</span><select class="mk-in" value="{{f.value}}" onChange="{{f.set}}" style="$in; margin-top: 5px; padding: 0 10px; cursor: pointer"><sc-for list="{{f.opts}}" as="o" hint-placeholder-count="3"><option value="{{o.v}}">{{o.label}}</option></sc-for></select></label></sc-if>'
          '<sc-if value="{{f.isToggle}}" hint-placeholder-val="{{false}}"><div style="display: flex; align-items: flex-start; gap: 12px"><button type="button" onClick="{{f.flip}}" aria-pressed="{{f.on}}" aria-label="{{f.label}}" style="position: relative; flex: none; width: 38px; height: 22px; margin-top: 1px; border: none; border-radius: 11px; background: {{f.track}}; cursor: pointer; transition: background .15s"><span style="position: absolute; top: 2px; left: {{f.knob}}; width: 18px; height: 18px; border-radius: 50%%; background: #ffffff; box-shadow: 0 1px 2px rgba(0,0,0,.2); transition: left .15s"></span></button><div><div style="font-size: 12.5px; font-weight: 700; color: #17161a">{{f.label}}</div><div style="$sub; font-size: 11.5px">{{f.note}}</div></div></div></sc-if>'
          '<sc-if value="{{f.isSeg}}" hint-placeholder-val="{{false}}"><div><div style="$lbl">{{f.label}}</div><div style="margin-top: 6px; display: grid; grid-template-columns: {{f.grid}}; gap: 8px"><sc-for list="{{f.opts}}" as="o" hint-placeholder-count="3"><button type="button" onClick="{{o.pick}}" aria-pressed="{{o.on}}" style="display: flex; align-items: flex-start; gap: 9px; text-align: left; border-radius: 11px; border: 1px solid {{o.bd}}; background: {{o.bg}}; padding: 10px 12px; cursor: pointer"><span style="flex: none; width: 14px; height: 14px; box-sizing: border-box; margin-top: 2px; border-radius: 50%%; border: {{o.ring}}; background: #ffffff"></span><span><span style="display: block; font-size: 12.5px; font-weight: 700; color: #17161a">{{o.label}}</span><sc-if value="{{o.hasNote}}" hint-placeholder-val="{{false}}"><span style="display: block; $sub; font-size: 11px">{{o.note}}</span></sc-if></span></button></sc-for></div></div></sc-if>'
          '<sc-if value="{{f.hasHelp}}" hint-placeholder-val="{{false}}"><div style="margin-top: 4px; $sub; font-size: 11px">{{f.help}}</div></sc-if>'
          '</div></sc-for></div>')
TICK = '<sc-if value="{{%(e)s}}" hint-placeholder-val="{{true}}"><span data-k="a" style="display: inline-block; animation: mk-tick .32s">{{%(v)s}}</span></sc-if><sc-if value="{{%(o)s}}" hint-placeholder-val="{{false}}"><span data-k="b" style="display: inline-block; animation: mk-tick .32s">{{%(v)s}}</span></sc-if>'


TOGS = ('<div style="display: flex; flex-direction: column; gap: 12px"><sc-for list="{{%s}}" as="r" hint-placeholder-count="3"><div style="display: flex; align-items: flex-start; gap: 12px"><button type="button" onClick="{{r.flip}}" aria-pressed="{{r.on}}" aria-label="{{r.t}}" '
        'style="position: relative; flex: none; width: 38px; height: 22px; margin-top: 1px; border: none; border-radius: 11px; background: {{r.track}}; cursor: pointer; transition: background .15s"><span style="position: absolute; top: 2px; left: {{r.knob}}; width: 18px; height: 18px; border-radius: 50%%; background: #ffffff; '
        'box-shadow: 0 1px 2px rgba(0,0,0,.2); transition: left .15s"></span></button><div style="min-width: 0"><div style="font-size: 12.5px; font-weight: 700; color: #17161a">{{r.t}}</div><div style="$sub; font-size: 11.5px">{{r.n}}</div></div></div></sc-for></div>')
STOREPICK = ('<sc-if value="{{sp.show}}" hint-placeholder-val="{{false}}"><div style="$card; padding: 10px 14px; display: flex; flex-wrap: wrap; align-items: center; gap: 10px 14px; border-color: #dcdaf7; background: #faf9ff"><span style="width: 30px; height: 30px; $tile; background: #f2f1fc; color: #4f4bcc">'
             '<ic n="store" s="15"/></span><span style="flex: 1 1 260px; min-width: 0"><span style="display: block; font-size: 12.5px; font-weight: 700; color: #17161a">These settings belong to one store</span><span style="display: block; $sub; font-size: 11.5px">'
             'You see all stores as a master. Pick the store to look at and change.</span></span><seg x="sp.seg"/></div></sc-if>')
VIEWS = ('<div style="display: flex; flex-wrap: wrap; align-items: center; gap: 6px"><span style="font-size: 10.5px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.08em; color: #8a877f">Views</span>'
         '<sc-for list="{{vw.rows}}" as="v" hint-placeholder-count="3"><span style="display: inline-flex; align-items: center; border-radius: 9px; border: 1px solid {{v.bd}}; background: {{v.bg}}">'
         '<button type="button" onClick="{{v.pick}}" title="{{v.tip}}" aria-pressed="{{v.on}}" style="border: none; background: none; height: 28px; padding: 0 10px; font-family: inherit; font-size: 12px; font-weight: 700; color: {{v.fg}}; cursor: pointer">{{v.label}}</button>'
         '<sc-if value="{{v.mine}}" hint-placeholder-val="{{false}}"><button type="button" onClick="{{v.del}}" aria-label="{{v.delT}}" title="{{v.delT}}" style="border: none; background: none; width: 24px; height: 28px; padding: 0; margin-left: -6px; color: #8a877f; cursor: pointer; display: inline-flex; align-items: center; justify-content: center"><ic n="x" s="11"/></button></sc-if></span></sc-for>'
         '<sc-if value="{{vw.canSave}}" hint-placeholder-val="{{false}}"><button type="button" onClick="{{vw.save}}" title="Keep the filters set now under a name" style="border: 1px dashed #c9c6f2; border-radius: 9px; background: #faf9ff; height: 28px; padding: 0 10px; font-family: inherit; font-size: 12px; font-weight: 700; color: #4f4bcc; cursor: pointer; display: inline-flex; align-items: center; gap: 5px"><ic n="plus" s="12"/>Save this view</button></sc-if></div>')
AUTOBTN = '<sc-if value="{{au.on}}" hint-placeholder-val="{{true}}"><button type="button" class="mk-b2" onClick="{{au.go}}" title="{{au.tip}}" style="$btn2; height: 40px; border-color: #dcdaf7; color: #4f4bcc"><ic n="spark" s="14"/>Ask Automation</button></sc-if>'
IOBTN = '<button type="button" class="mk-b2" onClick="{{io}}" style="$btn2; height: 40px"><ic n="swap" s="14"/>%s</button>'


def expand(html):
    # The frame of a phone board (status bar, header, chips; then "More", the bottom bar and the caption) is one source for every phone board.
    html = html.replace("<phones>", PHONE_HEAD).replace("</phones>", PHONE_TAIL)
    html = html.replace("<phoneboards/>", PHONE_BOARDS)
    def icon(m):
        attrs = dict(re.findall(r'(\w+)="([^"]*)"', m.group(1)))
        d = attrs.get("d") or ICONS[attrs["n"]]
        return SVG.format(s=attrs.get("s", "16"), w=attrs.get("w", "1.7"), d=d)

    A = lambda m: dict(re.findall(r'(\w+)="([^"]*)"', m.group(1)))
    html = re.sub(r'<slot ([^>]*?)>([\s\S]*?)</slot>', lambda m: slot_html(m), html)
    html = re.sub(r'<slot0 ([^>]*?)/>', lambda m: SLOT0 % A(m), html)
    html = re.sub(r'<plug ([^>]*?)/>', lambda m: PLUG % A(m), html)
    html = html.replace('<io/>', IOBTN % 'Import / Export').replace('<io1/>', IOBTN % 'Export')
    html = html.replace('<auto/>', AUTOBTN).replace('<views/>', VIEWS)
    html = html.replace('<storepick/>', STOREPICK)
    html = re.sub(r'<togs x="([\w.]+)"\s*/>', lambda m: TOGS % m.group(1), html)
    html = re.sub(r'<pill x="([\w.]+)"\s*/>', lambda m: PILL % {'x': m.group(1)}, html)
    html = re.sub(r'<stats x="([\w.]+)"\s*/>', lambda m: STATS % m.group(1), html)
    html = re.sub(r'<empty x="([\w.]+)"\s*/>', lambda m: EMPTY % {'x': m.group(1)}, html)
    html = re.sub(r'<search ([^>]*?)/>', lambda m: SEARCH % dict({'w': '280'}, **A(m)), html)
    html = re.sub(r'<kv x="([\w.]+)"\s*/>', lambda m: KV % m.group(1), html)
    html = re.sub(r'<bars ([^>]*?)/>', lambda m: BARS % dict({'gap': '4', 'h': '90'}, **A(m)), html)
    html = re.sub(r'<av ([^>]*?)/>', lambda m: AV % dict({'s': '28', 'f': '10'}, **A(m)), html)
    html = re.sub(r'<skel x="([\w.]+)"\s*/>', lambda m: SKEL % m.group(1), html)
    html = re.sub(r'<fields x="([\w.]+)"\s*/>', lambda m: FIELDS % m.group(1), html)
    html = re.sub(r'<seg x="([\w.]+)"\s*/>', lambda m: SEG % m.group(1), html)
    html = re.sub(r'<utabs x="([\w.]+)"\s*/>', lambda m: UTABS % m.group(1), html)
    html = re.sub(r'<tick v="([\w.]+)" e="([\w.]+)" o="([\w.]+)"\s*/>', lambda m: TICK % {'v': m.group(1), 'e': m.group(2), 'o': m.group(3)}, html)
    html = re.sub(r"<ic\s+([^>]*?)/>", icon, html)
    for name in sorted(MACROS, key=len, reverse=True):
        html = html.replace(name, MACROS[name])
    left = re.findall(r"\$[a-z][a-z0-9]+\b", re.sub(r"\{\{\s*\$index\s*\}\}", "", html))
    if left:
        raise SystemExit("unknown style macro: %s" % sorted(set(left))[:5])
    return html


def sections(text):
    out, name = {}, None
    for line in text.splitlines():
        if line.startswith("@@"):
            name = line[2:].strip()
            out[name] = []
        elif name:
            out[name].append(line)
    return {k: "\n".join(v).strip("\n") for k, v in out.items()}


def slot_list_js():
    """Every plugin slot the boards draw, read from the pages, so the Extend boards list them without typing them again: D.SLOTLIST = [{n, f, what}]."""
    out, seen = [], set()
    for p in sorted((KIT / "pages").glob("*.page")):
        text = p.read_text(encoding="utf-8")
        if p.stem == "Mobile":  # the slot of the shared phone frame is listed once, on the first phone board
            text = text.replace("</phones>", PHONE_TAIL)
        for m in re.finditer(r'<(slot0?|plug) n="(commerce:[^"]+)"([^>]*)>', text):
            if (p.stem, m.group(2)) in seen:
                continue
            seen.add((p.stem, m.group(2)))
            what = re.search(r'what="([^"]*)"', m.group(3))
            out.append({"n": m.group(2), "f": p.stem, "what": what.group(1) if what else "", "full": m.group(1) != "slot0"})
    return "  // Made by build.py from the pages: every plugin slot that is drawn. full: a plugin already fills it on its board.\n  D.SLOTLIST = " + json.dumps(out, ensure_ascii=False) + ";\n"


def data_js(page_text=None):
    """The sample data for one page: data.js plus only the data/*.js modules the page uses (directly or through another module)."""
    base = (KIT / "data.js").read_text()
    mods = {p.stem: p.read_text() for p in sorted((KIT / "data").glob("*.js"))} if (KIT / "data").exists() else {}
    mods["zz_slots"] = slot_list_js()
    if page_text is None:
        keep = list(mods)
    else:
        defines = {m: set(re.findall(r"\bD\.(\w+(?:\.\w+)?)\s*=(?!=)", t)) for m, t in mods.items()}
        uses = lambda text: set(re.findall(r"\bD\.(\w+(?:\.\w+)?)", text))

        def hit(defs, want):
            heads = {w.split(".")[0] for w in want}
            return any(d in want or d in heads or d.split(".")[0] in want for d in defs)

        keep, want = [], uses(page_text) | uses(base)
        changed = True
        while changed:
            changed = False
            for m in mods:
                if m not in keep and hit(defines[m], want):
                    keep.append(m)
                    want |= uses(mods[m])
                    changed = True
        keep = [m for m in mods if m in keep]
    base = base.replace("/*%%MORE_DATA%%*/", "\n".join(mods[m] for m in keep))
    return re.sub(r"function makeData\(\) \{", "makeData() {", base, count=1)


def bare_page(s, meta, shell, stem):
    """A page with its own chrome (the workflow builder): no admin menu, the same overlays and runtime."""
    top = shell[: shell.index("</helmet>") + len("</helmet>")]
    overlays = shell[shell.index('<sc-if value="{{sh.dr.open}}"') : shell.rindex("</div>\n</x-dc>")]
    page = top + '\n<div style="position: relative; font-family: Manrope, ui-sans-serif, system-ui, sans-serif">\n' + expand(s["main"]) + "\n" + overlays + "</div>\n</x-dc>\n"
    return page.replace("%%TITLE%%", meta.get("title", stem)).replace("%%STYLE%%", s.get("style", ""))


def page_parts(path):
    """The pieces of one page before they go into the shell: its sections, its meta, the expanded body and the title.
    The body is None for a page with its own chrome."""
    s = sections(path.read_text())
    meta = dict(line.split("=", 1) for line in s["meta"].splitlines() if "=" in line)
    if meta.get("shell") in ("builder", "bare"):
        return s, meta, None, None
    label, h1, sub = [x.strip() for x in s["head"].split("|")]
    label = re.sub(r"\[([^\]]+)\]\((\w+)\)", r'<a href="\2.dc.html" style="color: inherit; text-decoration: none">\1</a>', label)
    evals = ""
    if meta.get("eval"):
        evals = '<a class="mk-b2" href="Main.dc.html" onClick="{{sh.evalGo}}" title="Opens the eval suite of this page" style="$btn2; height: 40px; border-color: {{evalBd}}; background: {{evalBg}}; color: {{evalFg}}"><ic n="beaker" s="14"/>Evals: {{evalText}}</a>'
    head = (
        '<div style="display: flex; flex-wrap: wrap; align-items: flex-start; justify-content: space-between; gap: 16px"><div style="min-width: 0; flex: 1 1 420px">'
        f'<div style="font-size: 11px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.1em; color: #4f4bcc">{label}</div>'
        f'<div style="margin-top: 6px; display: flex; flex-wrap: wrap; align-items: center; gap: 12px"><h1 style="margin: 0; font-family: Newsreader, serif; font-size: 32px; font-weight: 500; line-height: 1.1; letter-spacing: -0.01em; color: #17161a">{h1}</h1>{s.get("h1", "")}</div>'
        f'<p style="margin: 8px 0 0; max-width: 760px; font-size: 13.5px; font-weight: 500; color: #6f6d68">{sub}</p></div>'
        f'<div style="display: flex; flex-wrap: wrap; align-items: center; justify-content: flex-end; gap: 10px; flex: none; max-width: 100%">{evals}{s.get("actions", "")}</div></div>'
    )
    body = expand(head + "\n" + s["main"])
    title = meta.get("title", h1)
    return s, meta, body, re.sub(r"\{\{.*?\}\}", "", title).strip() or path.stem


def build_page(path, shell, runtime, data):
    s, meta, body, title = page_parts(path)
    data = data_js(path.read_text())
    if body is None:
        return finish(bare_page(s, meta, shell, path.stem), s, meta, runtime, data, path.stem), meta
    page = shell.replace("%%SHAPE%%", shapes.bar(path.stem)).replace("%%TITLE%%", title).replace("%%MINH%%", meta["height"]).replace("%%STYLE%%", s.get("style", "")).replace("%%MAIN%%", body)
    return finish(page, s, meta, runtime, data, path.stem), meta


# The download of a board carries the board and what it imports. So every board hangs on one chain and one download holds them all:
# the Map imports the Overview, the Overview imports every other board. A board is shown in place only in a downloaded copy (see runtime.js).
def hub_via(stem):
    """Which imported board leads to which page, for this board: {page: the child to show}."""
    rest = [n for n in BUILT if n not in ("Main", "Map")]
    if stem == "Main":
        return {n: n for n in rest}
    if stem == "Map" and "Main" in BUILT:
        return {n: "Main" for n in ["Main"] + rest}
    return {}


def hub_wrap(page, stem):
    kids = sorted(set(hub_via(stem).values()))
    if not kids:
        return page
    a = page.index("</helmet>") + len("</helmet>")
    b = page.rindex("</x-dc>")
    imports = "".join(
        f'<sc-if value="{{{{sh.at.{k}}}}}" hint-placeholder-val="{{{{false}}}}"><dc-import name="{k}" start="{{{{sh.atName}}}}" hint-size="100%,900px"></dc-import></sc-if>\n' for k in kids)
    return page[:a] + '\n<sc-if value="{{sh.self}}" hint-placeholder-val="{{true}}">' + page[a:b] + "</sc-if>\n" + imports + page[b:]


def finish(page, s, meta, runtime, data, stem):
    page = hub_wrap(page, stem)
    rt = runtime.replace("STORE_KEY", "'mk-store-1'").replace("PER_STORE", PER_STORE_JS).replace("DESIGN_H", meta["height"]).replace("PAGE_FILE", json.dumps(stem + ".dc.html")).replace("PAGE_NAME", json.dumps(stem)).replace("HUB_VIA", json.dumps(hub_via(stem))).replace("EVAL_SUITE", json.dumps({"Bots": "bots", "Agents": "coding", "Checks": "checks", "Hub": "hub", "Library": "tools", "Knowledge": "knowledge", "Workflows": "steps"}.get(stem, "steps"))).replace("PAGE_TAB", json.dumps(meta["tab"])).replace("MENU.forEach", json.dumps(MENU) + ".forEach").replace("BUILT_PAGES", json.dumps(BUILT))
    assert "MENU" not in rt
    js = (
        "class Component extends DCLogic {\n"
        f"  icons() {{ return this._ic || (this._ic = {json.dumps(ICONS)}); }}\n"
        f"  {data}\n"
        f"{rt}"
        "  page(st, H, D) {\n"
        f"{s.get('js', '    return {};')}\n"
        "  }\n}"
    )
    props = json.dumps({"start": {"editor": None}, "$preview": {"width": 1440, "height": int(meta["height"])}})
    return page + f"<script type=\"text/x-dc\" data-dc-script data-props='{props}'>\n{js}\n</script>\n</body>\n</html>\n"


def main():
    args = sys.argv[1:]
    tag = args[args.index("--tag") + 1] if "--tag" in args else ""
    only = []
    if "--only" in args:
        for x in args[args.index("--only") + 1 :]:
            if x.startswith("--"):
                break
            only.append(x)
    OUT.mkdir(exist_ok=True)
    shell = expand_shell((KIT / "shell.html").read_text())
    runtime = (KIT / "runtime.js").read_text()
    data = data_js()
    metas = {}
    for path in sorted((KIT / "pages").glob("*.page")):
        out, meta = build_page(path, shell, runtime, data)
        metas[path.stem] = meta
        if not only or path.stem in only:
            (OUT / f"{path.stem}.dc.html").write_text(out)
            print("built", path.stem, len(out) // 1024, "KB")
    (KIT / "metas.json").write_text(json.dumps(metas, indent=1))
    preview(metas, tag)


def expand_shell(text):
    return expand(text)


def preview(metas, tag=""):
    pages = {}
    for f in sorted(OUT.glob("*.dc.html")):
        html = f.read_text()
        m = re.search(r'<script type="text/x-dc"[^>]*>([\s\S]*?)</script>', html)
        inner = html[html.index("<x-dc>") + 6 : m.start()]
        inner = re.sub(r"</x-dc>\s*$", "", inner.strip())
        h = re.search(r"<helmet>([\s\S]*?)</helmet>", inner)
        body = inner.replace(h.group(0), "") if h else inner
        t = re.search(r"<title>(.*?)</title>", html)
        mh = re.search(r"min-height: (\d+)px", body)
        pages[f.name.replace(".dc.html", "")] = {"head": h.group(1) if h else "", "body": body, "script": m.group(1), "title": t.group(1) if t else f.stem, "h": int(mh.group(1)) if mh else 1200}
    logo = pathlib.Path("/Users/shahryar/Documents/Programming/Elixir/mishka_cms/priv/static/images/mishka-logo.svg")
    import base64
    uri = "data:image/svg+xml;base64," + base64.b64encode(logo.read_bytes()).decode()
    blob = json.dumps(pages).replace("/_blob/72da7a9bd92001f6aa40e0fa608c15d9", uri).replace("</script>", "<\\/script>")
    mini = (KIT / "mini.js").read_text()
    (ROOT / "preview").mkdir(exist_ok=True)
    (ROOT / "preview" / ("app-%s.html" % tag if tag else "app.html")).write_text(
        '<!doctype html><html lang="en"><head><meta charset="utf-8"><title>Mishka Commerce preview</title><style>html,body{margin:0}</style></head><body><div id="mk-head"></div><div id="mk-root"></div>'
        f"<script>window.__PAGES__ = {blob};</script><script>{mini}</script></body></html>"
    )
    print("preview:", len(pages), "pages")


main()
