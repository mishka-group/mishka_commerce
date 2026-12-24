# The pages of the shop read less

To work here, start with [the guide of the area](../agents/storefront.md), "What a page reads".

## Unfinished

- `commerce-paused-note` asks the state of the store again, one query a page: it is given no visitor, and a site keeps its own copy of a
  block, so the change belongs to a next version of that block.
- What a visitor is told of the stock (`Stock.notes/2`) is still the dearest single question, about 150,000 reductions for any number of
  variants. Most of it is the units a set allows, which Ash builds each time.
- The CMS reads a page twice for a visit, for its HTML and for its socket.

## Done

- **One read of what two parts of a page need**: whether the store sells, the menu and the languages of a product were each read two to
  four times. They are in `Storefront.Source` and `Storefront.Visitor` now.
- **The pictures of collections** cost five queries for any number of them, and were four for each.
- **The products beside one** were read whole, as the admin reads them, only for their ids, and then again for the visitor.
- **A tile** of a product with no photo no longer reads the product again.
- **A list** counts what there is only when its first page is full.
- **The units of a variant** are one sum in the database and not three.

## Measured

One guest, one page, from its source to its last block, before and after. Reductions are what the BEAM worked, which a busy laptop does not change.

| Page, with 1, 8 and 100 products | Queries before | Queries after |
|---|---|---|
| the shop, with 1, 3 and 5 collections in the menu | 19, 31, 39 | 15, 19, 20 |
| a product | 31, 44, 44 | 19, 29, 29 |
| a collection | 20, 20, 20 | 17, 17, 17 |

| Page, with 8 products | Reductions before | Reductions after |
|---|---|---|
| the shop | 1,077,000 | 844,000 |
| a product | 1,910,000 | 1,328,000 |
| a collection | 879,000 | 810,000 |

The last cure, one sum for the units, takes about 50,000 more off each question about the stock and is not in the second table.
The language of a page costs nothing that can be measured.

`test/mishka_commerce/storefront/page_reads_test.exs` holds the number of queries with 1, 8 and 100 products.
