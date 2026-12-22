# The product editor

One page that adds a product and edits it (#31, lane 3.2).

## Done

- **The page**: `/commerce/products/new` and `/commerce/products/:id/edit`, one gervaz form with one save (ADR 0019). "Add
  product", "Edit" and the rows of "Texts that are missing" lead to it; `?language=` opens a language, `?at=sold_out` the rule
  for a variant that is sold out.
- **The draft** (`Editor.Draft`): options make the variants in one grid, and a variant that stays keeps its price, code and
  stock. Removing one says what is lost and asks first.
- **What is missing** before it can be sold is said in plain words, each with a link to its box.
- **Nothing typed is lost** (`Catalogue.KeptEdit`): what is typed is kept for its person after 0.8 seconds and offered when they come
  back. A link asks before it leaves. When somebody else saved meanwhile, the form says what they changed.
- **No secret is kept**: a key typed for a plugin's kind is taken out before the edit is kept, the page says it must be typed
  again, and the product refuses one, since `kind_data` is not sealed.
- **Plugins**: `commerce:product_edit:set`, `sections`, `related`, `sold_out`; a kind's own fields for the product and for each variant.
- **On the pages of others**: a press on a plugin's button on One customer and One discount runs its `handle`. One product and
  the drawer of Stock link to the sold-out rule.

## Decided

- One page, no wizard: name and price come first, the rest is folded and explained while the product is new. The
  board has the photos before the price.
- A product with parts is a set, so there is no switch for it.
- Each variant has a switch "On sale" and shows its photo; the board has a colour there.

## What the next lane must know

- A card for collections or custom fields is a group of the fragment `ProductForm`. What it saves goes in `content:`.
- A form with handlers of its own calls `TypedPick.close/3`, `settle/2` and `refuse/1` in them (`Editor.Picks`, `Submit`).
- A crumb of `Components` takes `:press` for a crumb that has to ask first.

## Left

`TODO.md`, "Products and One product": colours, barcode, low mark, renaming a value, a kind with a key.

## Checks

`editing_test.exs`, `draft_test.exs`, `product_edit_test.exs`, `typed_pick_test.exs`. A LiveView test sees neither the focus nor a key.

## Questions for the owner

None.
