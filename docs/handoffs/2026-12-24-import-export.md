# Import and export (lane 8.1)

To work here, start with [the guide of the area](../agents/io.md).

## Done

- **Lists** that go out and come back: products with their variants, collections, stock, customers, discounts, custom fields and rules. Orders and
  parcels only go out, a parcel from its own page.
- **The form** of every list: the rows shown, the ticked ones or all; the columns; the format; and for a file its try. A plugin's format or source
  is on it without a change.
- **A run**: tried first, followed on its page, stopped, taken up after a crash with no row done twice. Each problem row has its line, its column and
  a sentence.
- **Pictures** come by their address, before the row is saved. A file that has the whole catalogue makes the same one in an empty store.
- **Two kinds of plugin**, the format and the source, with a test case each, and two questions: `commerce:io:before_import` and
  `commerce:io:before_export`.

## Different from the issue and the plan

- Excel files are left to a plugin: there is no library for them here, and a spreadsheet opens the CSV.
- The pages of the shop and the texts of the emails keep their own CSV (`TODO.md`).
- The stock of a product is read-only in the file of products. The file of stock changes it.
- A product that is not in a cell of a collection stays in it. The products of the cell come first, in its order.
- Bringing the same address of a picture in again in a later run fetches it again.

## Open

An import of 100,000 rows was not run to its end, and an import is slow: see "Measured" in [the guide](../agents/io.md). The export of 100,000 customers took
31 seconds.
