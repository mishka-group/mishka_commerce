# The tabs and tiles of Products, fast, and the last places that locked the wrong way

## Done

- **`Catalogue.counts/1` adds up what each product keeps.** `OnSale` writes three numbers more: how many variants a product sells,
  how many are low or sold out, how many are sold out ([ADR 0036](../adr/0036-a-product-keeps-whether-it-is-sold-out-and-its-least-price.md)).
  The stock of no variant is asked. "Asked for" is one join from the few who wait.
- **The number a variant is low from** ends in `OnSale` by its own action, wherever it is called from.
- **`OnSale.mend/1` looks at a hundred products at a time**, so no question of it is longer than a database waits.
- **Who may not read products counts none of their variants.** Before, a packer got the number of variants beside 0 products.
- **Five deadlocks**, each shown by two people at once before it was cured: the usual box, the last pickup place, the places of a
  zone, the order of the ways to pay, and the keys of a provider (`SealSecrets`, so also a rate and a discount of a plugin's kind).
  `EventLock.wait/2` comes first in all.
- **Two lost writes found by those tests.** A page from before somebody else's change made a box usual, or moved a way to pay,
  and the write was dropped because the old row had the same value: no usual box, or two ways at one place. Both decide from the
  row they locked now.

## Measured with 100,000 products

A private database on this Mac with other work beside (load 22 to 25), the median of five, the same numbers before and after.
"Before" is master b96d92a.

| Question | Before | After |
|---|---|---|
| `Catalogue.counts/1` | 7,786 ms | 181 ms |
| of it, by EXPLAIN: products, low and asked for | 4,494 ms | 51 ms, one pass over the products, and 0.1 ms for asked for |
| of it: variants, low and sold out | 5,181 ms | in the same pass |
| of it: in no collection | 99 ms | 86 ms |
| the first 24 that are low | 20 ms | 7 ms |
| `OnSale.of_products/2` for one product, and for 500 | not measured | 73 ms, 751 ms |
| `OnSale.mend/1` of a store that is right | 5.1 s | 15.9 s |

No index was added: one pass over a store's products is what a count of every state costs.

## For who comes next

- A store of an older version has 0 in the new numbers until the job at the start of the node has been over it: 208 seconds for
  100,000 products under the load above.
- A plugin has no counted tab of its own on Products: `commerce:products:filters` draws only. One would need a new place.
- `set_provider_mode` with the row of an old page writes nothing when the mode is the one that page had, as above. The page
  itself reads the row again; code that calls it should too.

## Files for agents

- Updated: the guides (catalogue, stock, Ash), usage rules (kinds), todo, ADR 0036.
- Not needed: the skill and the guardrails (no new rule), the glossary (no new word); the changelog, which says only "Initial
  version" for 0.0.1.

## Questions for the owner

None.
