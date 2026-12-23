# Words a person reads

Hard rule 18 in detail. The backend is the core's, `MishkaCmsCore.Gettext`, as in every CMS extension; this repo has no
backend and no `priv/gettext` of its own. Current.

- A module that shows text: `use Gettext, backend: MishkaCmsCore.Gettext`, then `gettext/1,2`
  and `dgettext/2` (a domain only when the core has it).
- How a message is written (MessageFormat 2, plural forms, isolates), in which language a task or a job speaks, and how a number,
  a date or a list is formatted: the `mishka-localize-image` skill, `references/languages.md`. Here a text that leaves the page is
  the API's answer, an invoice, a kept log line, a mail, a CSV cell or a name, and a test compares through
  `MishkaCommerce.ConnCase.unmarked/1`.
- A message that counts takes the count as a number and never as `Localized.number/1`, and names what it counts with plural forms
  (`test/mishka_commerce/counted_words_test.exs`). Names with "4 more" behind them are `Bidi.named/2`.
- A task of a page is started with `MishkaGervaz.Messages.start_async/4`, or its words are English.
- A list is `Localized.list/2`, `Bidi.listed/1` or `Languages.names/1`, never `Enum.join/2` with a comma.
- **What the pages of the shop say to a visitor from code** is a runtime word: name its key in `words/0` of the area
  (`MishkaCommerce.Area`), and on the used keys event as `Storefront.Hooks.Words` does, or "Remove unused" deletes it. The page
  Languages and currencies counts how much of them is translated.
- A text that is kept in the site from then on, as the first wording of a policy page (`Storefront.PolicyTexts`), is `gettext_noop/1`
  said with `Localized.plain/3` inside `Languages.speaking/2`. The page that offers it says when it is still in English.
- Texts people typed that are joined on one line (an address, the values of a variant) go through
  `MishkaCommerce.Helpers.Bidi`, so an Arabic part does not turn its neighbours round.
- A permission name is written whole (`~w(admin:dashboard:commerce:order admin:dashboard:commerce:refund)`),
  never glued from pieces; a prefix is `{:under, prefix}`.
- Text declared at compile time (sidebar items, the installer's `extra`,
  settings): `gettext_noop/1`, translated where it is drawn.
- The domain and every resource with gervaz tables or forms:
  `use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext`.
- A refusal or an error a person reads is a translated sentence (`MishkaGervaz.Errors.translate_error/2`
  for Ash errors), never `inspect/1` or an exception's text.
- Never a literal string in a template, a flash or a notice.
- **English alone.** No text in another language, and no map of texts by language, stands in `lib` or `priv`, but for the products of
  the sample shops in the seed (`code_design_test.exs` finds one). The site translates: runtime words on the CMS page Translations,
  gettext in its own catalogue, where `mix mishka_cms_core.gettext.collect`, run in the site, gathers the messages of every package it
  installed. ADR 0060 has the reason.
- A test that needs a translated word writes it: `translated(world, "es", "Sold out", "Agotado")` of `MishkaCommerce.Test.Storefront`.
  A gettext message with no translation begins with `[es] ` in a test.
