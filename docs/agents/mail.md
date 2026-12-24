# Emails: a guide of the area

Read this before you change `lib/mishka_commerce/mail/`, the page Emails, or have an email sent. Why it is so is in
[ADR 0051](../adr/0051-an-email-is-a-row-before-it-is-sent.md).

## Where things are

| What | Where |
|---|---|
| have an email sent | `mail/mail.ex`: `post/3` for an email that is due, `heard/3` for what a provider says later, `forget/2` for an address that is erased |
| which emails there are | `mail/kind.ex`; the plugins' come from `plugin/email.ex` |
| the words, English only | the heading, the text and the button beside the email in `mail/kind.ex`; the small ones (rows, foot, pages behind a link) in `mail/words.ex` |
| the words and the switch of a store | `mail/email_template.ex`, read and written only through `mail/templates.ex` |
| words in braces | `mail/braces.ex`, `plugin/email_word.ex` |
| one message to one person, and its job | `mail/letter.ex` with `__changes/send.ex`; what is checked as it leaves in `mail/sending.ex` |
| when each goes | `mail/moments.ex`, from the signals of orders, stock and buyers |
| how it is written | `mail/writer.ex` makes a `Sheet`; `html.ex` and `plain.ex` draw it. Amounts: `mail/amounts.ex` alone |
| the pages behind a link | pages of the site: which there are in `mail/link_pages.ex`, what they show in `mail/link_source.ex`, their blocks in `priv/kit_src/`, head, headers and preview in `mail/hooks/page/` |
| a press on one of them, and the links of emails sent before | `controllers/mail_controller.ex`, which draws nothing; the rules of the key in `mail/behind_link.ex` |
| the admin page | `live/admin/dashboard/emails/`, `parts/emails/`; its numbers in `mail/sent.ex`, the records of the domain in `mail/domains.ex` |
| what the team is told | `mail/hooks/team.ex`, through the core's `Notify` |
| test verbs | `MishkaCommerce.Test.Mail`: `mails_go/1`, `letters/2` |

## To add an email

1. A map in `Kind.own/0`, with its heading, text and button in English and in no other language.
2. Say when it goes: in `Moments`, from a signal, or with `Mail.post/3` in the transaction of what happened.
3. If something may take the reason for it away before it leaves, say so in `Moments.still?/2`.
4. Drop `later: true` from an email that was waiting for your lane: `retok`, `cart1` to `cart3`, `mydata`.

## What must stay true

1. A letter is one row for each `email`, `once` and `channel`. Nothing sends without one, so nothing is sent twice.
2. The row is written with what happened, or by a job written with it. The text is written as the job runs.
3. Whether it may still go is asked as it leaves: the switch, the consent, the stop link, the state of the order.
4. An advert needs a yes to emails and has the stop link; an email the buyer asked for has the link and needs no other yes. An email of an
   order has neither.
5. A test order never has the buyer's address in its letter, and no way of a plugin gets it. It goes to `commerce.emails.test_address` or to nobody.
6. The preview and "Send a test" have a `Sample`, never a buyer. A test goes to the address of whoever presses.
7. The address, the name and the reason a provider gave are behind the permission for orders or customers, by field policy.
8. A link has a key of its own, the page behind it changes nothing on a `GET`, and nothing of it is logged by us.
   A key of no order is the 404 of the site; one nobody has on the other two pages reads as one that worked, so nobody learns who is written to.
9. An amount is worded by `Mail.Amounts` and stored nowhere here.
10. A text is saved only when every word in braces is known. All that is typed is text and never HTML.

11. A step of an order is told a minute after it (`Moments.wait/1`), so one that is taken back tells nobody. A letter held back as
    `:no_longer` waits anew when its reason is true again; any other is never written twice.

12. Nothing here is in another language. Each English text is a key of the site, in `Area.words/0` and named on
    `runtime:translations:used_keys`. What the store wrote on the page Emails wins over its translation, and that over the English.

13. An email is written of the moment it leaves. Where more than one text may be true, `Kind` has them in `instead` and `mail/as_it_is.ex` picks: an
    order that left is not told "we are packing it", and money given back by hand is not told "back the way you paid". A new promise in a text needs its line there.

14. No email a buyer must be able to stop goes out while the site does not show the page that stops it (`:no_stop_page`).
15. A link between two of these pages is an `href` and never a `navigate`: the policy that lets a form lead to a provider is a header of the
    page, and a `navigate` keeps the header of the page before.

## Traps

- `{days}` in a text is `%{days}` in its key: a brace alone is a literal to MessageFormat 2. `Words.translated/3` takes `%{days}` and `{$days}` back to
  `{days}`, so `Braces.fill/2` stays the one place that fills. A translation of the heading alone counts for nothing: both or none.
- Give `Translations.register/2` each key once: a core before its pull request 241 drops the whole call, and says nothing, when one is there twice.
- A test that needs another language writes it: `translates(world, "ar", %{key => text})`.
- `Templates.written/4` answers for exactly one language; `words/4` is what a buyer gets, with the language it found. Lay out by the second.
- `Mail.Html.render/2` takes the page's nonce for a preview: without it the browser of the seller drops the `<style>`.
- The core's mailer reports taken and failed, not bounced or opened. "Opened" is a dash until a plugin calls `Mail.heard/3`.
- `skipped` with `:not_taken` is a way of a plugin that did not want the message. The list leaves it out.
- The error of a text uses `%{word}`: gervaz fills those and no others.
