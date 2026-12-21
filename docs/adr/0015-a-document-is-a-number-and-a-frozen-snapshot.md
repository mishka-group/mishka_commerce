# An invoice or credit note is a number and a frozen snapshot; its file is drawn on demand

Books need an invoice to stay as it was issued, also after a product is renamed or a buyer erased.
`Document` rows are insert-only: a number taken atomically from the store's counter and a snapshot
(seller, buyer, lines, tax, totals, language). The file a person downloads is drawn from the snapshot
when asked, by a `DocumentRenderer` plugin kind with one built-in renderer, and is not stored. No
headless browser is added to draw it.

## Consequences

An erase leaves the document's snapshot, and the page says why. The built-in renderer is picked by
its builder from the newest Hex packages that draw a PDF on the BEAM; an HTML print view is the floor
if none fits the CI.
