# Collections, made tight for a visitor and fast for a large store

The review of the Collections area worked through, and five faults a tester saw.

## Done

- **A visitor reads through one action**, `Product :public_in_collection` (`public_products_in_collection`), under their own policies.
  `Collections.query` read as the system and answered for hidden and deleted collections, with closed fields; it is the admin's now.
- **Undo of "Show in the menu"** hides a hidden collection again. Every Undo takes back only what still is as the press left it.
- **A switch sets** what the person saw, and **the cross of a rule** drops that rule and no other, on a page that is behind too.
- **A number of a rule** is held to its least and most in the resource as on the page, and reaches a plugin as one type.
- **A save of a product takes its collections in one order**: two saves could wait for each other.
- **Kept facts**: `sold_out` and `price_from` on the product, true at every moment ([ADR 0036](../adr/0036-a-product-keeps-whether-it-is-sold-out-and-its-least-price.md)).
- **Counts**: each collection and rule asked alone, in no order, up to 1,000, after the page is drawn, one after the other.
- **"Not sold out" fits what the site shows**, a product sold ahead too.
- **"Shown with this product"** takes no place for a draft and shows nothing the store hides.
- **The form of a new one**: a hidden half typed rule or product name stops no save and is there again after a switch back; each
  name and line says its language, and the line is offered at once.
- **A hidden collection says** that the site shows none of it and that its address is not found.
- **An Undo stays 20 seconds**, and the list of "Add products" has its full height.

## Measured with 100,000 products

A private database on this Mac, the median of three. "Before" is master 744c2b0.

| Question | Before | After |
|---|---|---|
| the numbers of six collections | 5,202 ms, before the page | 57 ms, and 41 ms for what the site shows, after it |
| the first 24, best sold: price under 40; one type; an option | 1,685; 127; 420 ms | 210; 44; 165 ms |
| the first 24 under 40: newest; cheapest; by name | 965; 1,182; 1,850 ms | 20; 1; 89 ms |
| what the rules fit: price and stock; type; option; dear | 3,409; 55; 910; 2,107 ms | 9; 9; 23; 23 ms |
| who is just outside | 2,988 ms | 45 ms |
| the photos of six cards | 2,118 ms | 445 ms |
| live products in none | 1,453 ms | 306 ms |
| `Catalogue.counts/1` (Products) | 8,869 ms | 3,379 ms |
| fifty buyers of one product at once, the last | not measured | 0.7 s; one alone 17 ms |

The order "best sold" is the dear one left: it adds up what was sent. A kept number of units sent belongs to the orders lane.

## For who comes next

- A store of an older version is set right by the job at the start of the node, once: 99 seconds for 100,000 products.
- An Undo of "left the menu" puts it at the end of the menu.
- Orders call `Stock.take` as they are placed and `Stock.release` as they are cancelled, once each, in the transaction of the
  order and after its own locks. Both pass `OnSale`, so nothing was changed there. `orders/on_sale_test.exs` and
  `orders/on_sale_at_once_test.exs` hold it: the last unit, two buyers of it, a cancel, a payment that is too late, a price at
  the same moment. A part that comes later and moves stock another way than through `Stock` calls `OnSale.of_variants/2` itself.
- Those tests found one deadlock: a save of a set held its parts and then waited for the lock of the store's event log, which a new
  price has first. A collection that is filled or moved did the same. `EventLock.wait/2` comes first in both; TODO.md names the
  actions of other areas that still lock the other way.
- One commit waits on gervaz's `feat/commerce-needs`: a refusal of a hidden field is said on the form, and the time of a toast starts
  when it is drawn. Commerce does not need them.

## Files for agents

- Updated: the guides (catalogue, stock), usage rules (kinds), glossary, todo, friction, index, ADR 0032. New: ADR 0036.
- Not needed: the skill and the guardrails (no new rule); the changelog, which says only "Initial version" for 0.0.1.

## Questions for the owner

None.
