# A block of the shop asks one Elixir door, and only draws

What a visitor sees is made of blocks of the CMS (ADR 0018), and a seller may edit each. So a block holds no rule. It calls
`MishkaCommerce.Storefront`, which reads as the visitor and answers an `Item` with everything said: the price with its tax words, the
sale, "from", the words of the stock, the address. A block that was edited can show less than the answer, never more, and no
template counts, rounds or compares.

The other way was the core's own bindings: a block names a resource and a filter, and the template formats the fields. Then a
price rule stands in every template a seller copied, and a fix of ours never reaches it. The bundle is made from
`priv/kit_src` by `mix mishka_commerce.kit.build`, so a template is reviewed as a file and not as a line of JSON.

A page of the shop is found by what its `extra` says it shows (`"record" => "commerce:product"`), never by its path or its slug, so
a seller moves it and every link follows.
