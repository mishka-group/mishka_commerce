# A product is saved whole, and has an address in each language

A product's texts, options, variants, photos, parts and related products are rows of their own, and only
the product's own save writes them, in one transaction (`MishkaCommerce.Catalogue.Content`). A list that
is given is the whole list; one left out is untouched. So the rules that need more than one row (the main
language has a name, a variant has a value of each option, a set has one variant, a live product stays
sellable) are kept in one place, two people are kept apart by one `version`, and the log has one act.

The address is on `ProductText`, unique in a store and a language, where the plan had one `slug` on the
product: a page in Spanish has a Spanish address, and search engines and readers both expect it. One that
was live is kept in `former_slugs`, for the shop to send a visitor on.

## Considered options

- Actions on each part, as the editor's tabs save. Refused: a product between two saves can break every
  rule above, and the version of one part says nothing of the others. A price or a low mark typed in a
  list keeps an action of its own (`:reprice`, `:set_low_mark`).
- The core's language editions, one product a language, as Blog has. Refused: stock, price and orders
  belong to one product, whatever language it is read in.
