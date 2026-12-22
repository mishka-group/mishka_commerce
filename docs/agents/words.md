# Words a person reads

Hard rule 18 in detail. The backend is the core's, `MishkaCmsCore.Gettext`, as in every CMS extension; this repo has no
backend and no `priv/gettext` of its own. Current.

- A module that shows text: `use Gettext, backend: MishkaCmsCore.Gettext`, then `gettext/1,2`
  and `dgettext/2` (a domain only when the core has it).
- Messages are MessageFormat 2, as the core's Localize layer reads them: `{$name}` placeholders,
  a literal brace escaped (`\\{`), a plural as one message with `.input {$count :number}` and
  `.match` (no `ngettext`). A page's values come wrapped in bidi isolates; text that is stored or
  leaves a page (the API's answer, an invoice, a kept log line, a mail, a
  name) goes through `MishkaCmsCore.Localized.plain/3` with a `gettext_noop/1` msgid, and has
  none. A test compares through `MishkaCommerce.ConnCase.unmarked/1`.
- Texts people typed that are joined on one line (an address, the values of a variant) go through
  `MishkaCommerce.Helpers.Bidi`, so an Arabic part does not turn its neighbours round.
- Work in another process (a task, a job) is worded by the caller, or through
  `MishkaGervaz.Messages.start_async/4` and `assign_async/4` on a page: a task has no locale.
- A permission name is written whole (`~w(admin:dashboard:commerce:order admin:dashboard:commerce:refund)`),
  never glued from pieces; a prefix is `{:under, prefix}`.
- Text declared at compile time (sidebar items, the installer's `extra`,
  settings): `gettext_noop/1`, translated where it is drawn.
- The domain and every resource with gervaz tables or forms:
  `use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext`.
- A refusal or an error a person reads is a translated sentence (`MishkaGervaz.Errors.translate_error/2`
  for Ash errors), never `inspect/1` or an exception's text.
- Never a literal string in a template, a flash or a notice.
- The core collects extensions' messages with `mix mishka_cms_core.gettext.extensions <paths>` into its public `.pot`
  files. While this repo is private (`gh repo view mishka-group/mishka_commerce --json visibility`) never pass its path
  to that task; how its translations ship is the owner's decision (`FRICTION.md`).
