# An extension brings its words in English alone

Commerce brought the words of the shop in four more languages, in `priv/storefront/words.json`, wrote them into the Translations of each
site, and brought the first texts of the policy pages the same way. The owner decided against it (2026-12-23), and both files are gone.

An extension is in English. The site that hosts it is where it is translated, in one of two places:

- **What a visitor reads** is a key of the site's own (`MishkaCmsCore.Runtime.Translations`). Commerce makes each of its keys a row in
  every language the site has, when the shop is set up and when a language is added, and names them on
  `runtime:translations:used_keys`. A person translates them on the CMS page Translations, and they show at once.
- **What our code says**, the admin and the first texts of the policy pages, is `gettext` with the backend of the core. Whoever runs the
  site gathers it into the site's catalogue with `mix mishka_cms_core.gettext.collect` and translates it there.

What is not translated is shown in English, and the pages Languages and Storefront say so and lead to where it is done.

The reason: mishka_blog and mishka_document work so, and a site that has all three translates them in one place, in one way. Four
languages of ours would never be the ones a site needs. A word brought twice, by us and by the site, also has two owners: nobody can say
which one a release may change.

One thing is still written into a row: the English of the keys that count, since one row holds both "1 product" and "5 products".
mishka_blog does the same.

This changes what no record said but the code did. ADR 0048 (a search knows the stems of thirty languages) and ADR 0049 (an option is
said in each language of the store) stay as they are: those are rules of a language and texts of a seller, not texts of ours.

What follows: a new shop in Spanish is in English until somebody translates it. A site that got our words before keeps them, as its own.
The product names of the sample shops stay in their languages, in the seed alone. `code_design_test.exs` refuses a text in another language.
