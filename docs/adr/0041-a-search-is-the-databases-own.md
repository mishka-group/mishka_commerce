# The search of the shop is full text search of PostgreSQL, and a better one is a plugin

What is kept of a word, and that a part of it is enough, is in [ADR 0048](0048-a-search-reads-every-language-the-same-way.md).

The words of a product, in each of its languages, are kept as a `tsvector` the database makes itself, with an index. The name counts
more than the text. The words are taken with the `simple` dictionary, since a store has languages PostgreSQL knows no stems of, and
the start of a word is enough. A seller says which words mean the same. Measured with 100,000 products: see
`docs/handoffs/2026-12-23-storefront.md`.

A search engine of its own would be one more thing for every shop to run. A store that needs one adds a
`MishkaCommerce.Plugin.SearchSource`. It answers ids and no more: Commerce reads them again as the visitor, so no plugin can show a
draft, and a source that fails is passed over.
