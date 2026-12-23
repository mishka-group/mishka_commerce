# A search reads every language the same way, with functions of our own in the database

[ADR 0041](0041-a-search-is-the-databases-own.md) kept the words of a product with the `simple` dictionary. That finds the start of a
word, letter by letter: 抹茶 is no word of its own in a Japanese name, "mugs" is not "mug", القهوة is not قهوة, and nobody finds "ware" in
"stoneware". It is still full text search of PostgreSQL, with one index and one operator. What is kept has changed, and
`MishkaCommerce.Storefront.SearchFunctions` writes it:

- one spelling for what people write in several: accents, capitals, vowel marks, tatweel, the forms of alef, ye, kaf and he, digits;
- the stem of each word, in the thirty languages PostgreSQL knows; every other language has the rest of this list;
- each ending of a word, from its third last letter on, so any part of three letters is found;
- in a script without spaces (Japanese, Chinese, Thai, Lao, Khmer, Myanmar, Korean) the three letters from every place on, so one letter
  is enough to search.

A list is ordered by the word itself in the name, then a part of a word in the name, then the text.

`pg_trgm` was measured beside it. It finds nothing for one or two letters, which is most of what is searched in Japanese and Chinese, and
knows no stems, so it would need a second index and a second question, and a host that allows an extension. Ours asks nothing of the host:
the functions come in by a migration that `mix ash.codegen` writes, declared in `postgres_extensions`.

What it costs with 100,000 products: 95 MB of index, 71 MB with `pg_trgm`, and about 2 ms more to save a long text.

It finds no broken plural of Arabic (فناجين for فنجان) and does not take a typed word apart (Kaffeetasse does not find "Tasse für Kaffee",
though Tasse finds Kaffeetasse). A line of words that mean the same helps there. A store that needs more adds a `MishkaCommerce.Plugin.SearchSource`, as before.
