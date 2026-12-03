"""How each board is built with mishka_gervaz.

One entry per board: (short label for the dark design bar, [(kind, what)]).
Kinds: T = the built-in table, F = a built-in form mode, C = a custom template or LiveView made of gervaz parts,
U = something gervaz does not have yet (goes upstream into gervaz, so every extension gets it).
Read by build.py (the dark bar of every board) and layout.py (the card on the Map).
"""

KINDS = {
    "T": ("Table", "#e9f2ff", "#1f5fbf", "The gervaz table as it is: columns, filters, tabs with counts, sort, pages, row and bulk actions, live rows. Under 980 px it shows as cards by itself."),
    "F": ("Form", "#edf7f1", "#177a53", "A gervaz form as it is: standard, tabs or wizard, on a page, in a drawer or as a sheet."),
    "C": ("Custom template", "#fff4e0", "#9a5b00", "A template or LiveView of Commerce made of gervaz parts, the way Blog and Document do it."),
    "U": ("Into gervaz", "#fdecef", "#b3261e", "Not in gervaz yet. It is added to gervaz itself, so every extension gets it."),
}

SHAPES = {
    "Map": ("Not an admin page", [("C", "A page of the design only")]),
    "Main": ("Dashboard of the CMS", [("C", "Cards are widgets of the CMS dashboard: arrange, hide, card library"), ("C", "Charts are Commerce components")]),
    "Live": ("Custom live page", [("C", "One LiveView fed by PubSub"), ("T", "The stream is a live table in load-more mode")]),
    "Reports": ("Custom page, tables", [("C", "Report cards and charts"), ("T", "Each report opens as a table"), ("U", "Export, saved views")]),
    "Orders": ("Table, drawer form", [("T", "Tabs with counts, filters, bulk actions, live rows"), ("F", "New order: one form in a drawer"), ("U", "Saved views, export")]),
    "Order": ("Detail template, drawer forms", [("C", "Detail page with the steps and the timeline"), ("F", "Refund, edit, note: forms in a drawer"), ("T", "Lines and payments as small tables")]),
    "Products": ("Table or gallery", [("T", "Table and MediaGallery, switchable"), ("T", "Bulk actions"), ("U", "Bulk edit grid, saved views, export")]),
    "Product": ("Detail template", [("C", "Detail page with small charts"), ("T", "Variants and stock as tables")]),
    "ProductEdit": ("Tabs form, wizard when new", [("F", "Tabs form; a wizard for a new product, each step saves a draft"), ("F", "Upload, relation pickers, key list"), ("C", "Variant matrix: a custom field type")]),
    "Collections": ("Gallery table", [("T", "MediaGallery template"), ("F", "New collection in a drawer")]),
    "Collection": ("Form, table", [("F", "Standard form; the rules are a key list"), ("T", "The products as a table"), ("U", "Drag to reorder")]),
    "Stock": ("Table, drawer form", [("T", "Filters and tabs"), ("F", "Receive, move, adjust in a drawer"), ("U", "Edit in the row"), ("C", "Count the shelf mode")]),
    "Fulfilment": ("Lanes template", [("C", "Lanes over the same live rows as the orders table"), ("T", "List view is the table"), ("U", "A lanes template for gervaz")]),
    "Shipment": ("Detail template", [("C", "Detail page with tracking steps"), ("F", "Hand-over and a problem: confirms with a reason")]),
    "Returns": ("Table", [("T", "Tabs with counts, row actions"), ("U", "Saved views, export")]),
    "Return": ("Detail template", [("C", "Detail page with steps and photos"), ("F", "Decide and refund: confirms, a decline asks for the reason")]),
    "Carts": ("Table", [("T", "Filters, bulk reminder"), ("C", "Head numbers above the table")]),
    "Cart": ("Detail template", [("C", "Detail page"), ("F", "Reminder form in a drawer")]),
    "Customers": ("Table", [("T", "Filters, bulk actions"), ("F", "New customer in a drawer"), ("U", "Saved views, export")]),
    "Customer": ("Detail template", [("C", "Detail page with small charts"), ("T", "Orders and addresses as tables"), ("F", "Edit, note, credit in a drawer")]),
    "Segments": ("Table, form", [("T", "The segments"), ("F", "Rules as a key list, live count")]),
    "Discounts": ("Table, drawer form", [("T", "Tabs with counts"), ("F", "New discount: one form, its fields follow the kind")]),
    "Discount": ("Standard form", [("F", "Standard form, relation pickers"), ("C", "Use chart at the side")]),
    "Shipping": ("Settings page, card lists", [("C", "Settings page"), ("T", "Zones as cards with their rates inside; couriers as cards"), ("F", "New zone, box, pickup place, local delivery in a drawer")]),
    "Zone": ("Detail template", [("C", "Detail page: rates, countries, latest parcels"), ("F", "A rate and the name in a drawer; the rates are rows of a nested list")]),
    "Providers": ("Card list", [("T", "MediaGallery template, one card a provider"), ("C", "Health line on the card")]),
    "Provider": ("Detail template, form", [("C", "Detail page: health, ways to pay, webhooks"), ("F", "Keys and settings: a form made from the plugin's own settings struct"), ("C", "Test payment panel")]),
    "Tax": ("Settings form, table", [("F", "Standard form with switches"), ("T", "Registrations as a table")]),
    "Payouts": ("Table", [("T", "Payouts with filters"), ("C", "Balance cards above the table"), ("U", "Export")]),
    "Kit": ("Custom page", [("C", "The page builder of the CMS owns the pages; this page lists and links them")]),
    "Languages": ("Settings page, tables", [("C", "Settings page"), ("T", "Languages and currencies as tables"), ("F", "Add a language or a currency in a drawer")]),
    "Emails": ("Grouped list, form", [("T", "The emails as a grouped list with a switch each"), ("F", "Text form with a live preview at the side")]),
    "Settings": ("Settings page of cards", [("C", "Cards of switches by area (orders, stock, buyers)"), ("F", "Small forms in a drawer, one store at a time")]),
    "Modules": ("Card list", [("T", "MediaGallery template over the plugins of mishka_installer"), ("C", "Health and slot lines")]),
    "Module": ("Detail template, form", [("C", "Detail page"), ("F", "Settings form made from the plugin's own settings struct")]),
    "Flow": ("Custom editor", [("C", "The order steps as a line of cards"), ("F", "One step in a drawer"), ("U", "Drag to reorder")]),
    "Rules": ("Table, form", [("T", "The rules"), ("F", "When and then as key lists")]),
    "Fields": ("Table, drawer form", [("T", "Fields by record"), ("F", "One field in a drawer, choice cards for its type")]),
    "Developers": ("Sections of tables", [("T", "Keys, webhooks, deliveries"), ("F", "New key and webhook in a drawer")]),
    "Stores": ("Table, wizard form", [("T", "Table or cards"), ("F", "New store: wizard")]),
    "Store": ("Detail template", [("C", "Detail page with the set-up steps"), ("F", "Pause and close ask for a reason; the store is edited in Settings")]),
    "Plan": ("Custom page", [("C", "Plan cards and use meters"), ("T", "Bills as a table")]),
    "Mobile": ("Same pages, narrow", [("T", "Every list is the table in its card shape"), ("F", "Forms open as sheets"), ("C", "Phone frame, bottom bar")]),
    "MobSell": ("Same pages, narrow", [("T", "Lists as cards"), ("C", "Live and lanes templates, narrow"), ("F", "Decide a return as a sheet")]),
    "MobCat": ("Same pages, narrow", [("T", "Lists as cards"), ("F", "New product: wizard as a sheet"), ("C", "Camera and scan fields")]),
    "MobBuy": ("Same pages, narrow", [("T", "Lists as cards"), ("F", "New code: one sheet")]),
    "MobSet": ("Same pages, narrow", [("F", "Settings forms as sheets"), ("T", "Lists as cards")]),
    "MobExt": ("Same pages, narrow", [("T", "Lists as cards"), ("C", "Flow shown as steps"), ("F", "Plugin settings as a sheet")]),
}

UPSTREAM = [
    ("Saved views", "A person saves a filter set as a tab. Today a view is written in code."),
    ("Export", "Every table hands its rows to the shared Import / Export form."),
    ("Edit in the row", "A number or a switch is changed in the list (stock, price)."),
    ("Drag to reorder", "Rows and cards keep an order a person sets (collection, order steps)."),
    ("Lanes template", "The same rows grouped in columns by a field (fulfilment)."),
    ("Review step", "A wizard ends on a summary of what will be saved."),
    ("Read mode", "A form shows a record without edit fields (detail pages)."),
    ("Head cards", "A row of numbers above a table, from the same query."),
]


def chip(kind, text=None, small=False):
    name, bg, fg, _ = KINDS[kind]
    return (f'<span style="display: inline-flex; align-items: baseline; gap: 5px; border-radius: 6px; padding: {"1px 6px" if small else "2px 7px"}; background: {bg}; font-size: 11px; font-weight: 600; color: #3b3944">'
            f'<span style="font-size: 9.5px; font-weight: 800; letter-spacing: 0.04em; text-transform: uppercase; color: {fg}; white-space: nowrap">{name}</span>' + (f'<span>{text}</span>' if text else "") + "</span>")


def bar(stem):
    """The piece of the dark design bar: the short label, the parts in the title."""
    label, parts = SHAPES.get(stem, ("Custom page", [("C", "A page of Commerce")]))
    tip = "Built with mishka_gervaz. " + " ".join(f"{KINDS[k][0]}: {t}." for k, t in parts)
    return (f'<span title="{tip}" style="display: inline-flex; align-items: center; gap: 6px; border-radius: 8px; padding: 2px 9px; background: #2a2930; color: #d9d7e6; white-space: nowrap; cursor: help">'
            f'<span style="color: #9a98a3">gervaz</span>{label}</span>')
