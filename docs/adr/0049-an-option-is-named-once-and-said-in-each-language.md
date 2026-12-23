# An option and its values are named once, and said in each language

A seller can write an option and its values in every language of the store. A filter, the address of a list, a variant, a SKU and an
order all name a value, so a value that changed with the language would break each of them.

An option keeps one `name` and its `values`, in the main language of the site: that is what everything names it by, in every
language. Its other words are `texts`, a list on the option itself (`language`, `name` and `values`, the word for each value), written
only by the save of its product. `Catalogue.Helpers.OptionWords` is the one place that reads them, from the first language that has a
word, and with none it says the identity.

So `?option[Size][]=Large` is the address of a filter in Spanish too, and the page shows "Talla" and "Grande". An address that uses
the translated word finds no such option, and is not narrowed.

A line of an order copies the words of its options in the language it copies the name in, and keeps them when a word changes later.

A row per word, as a product's own texts have, was left out: nothing searches or counts one word alone, and a product has at most three
options. The words live and go with the option.

What follows: a site that changes its main language keeps the old identities until somebody renames them. "Missing texts" asks for no
word where a value is said the same everywhere, as `XL` or `250 ml`.
