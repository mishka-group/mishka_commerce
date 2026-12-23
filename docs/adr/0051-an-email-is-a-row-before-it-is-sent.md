# An email is a row before it is sent

A shop has to send each email once, although a job runs again, two nodes run the same one, a webhook comes twice and a plugin asks as often as it
likes. The mailer of the CMS sends what it is given, as often as it is given it.

**So each message is a row first** (`Mail.Letter`): one for each email, thing it is about and way it goes, held by the database. The row is
written with what happened. Its job writes the text as late as it can, turns the row from `waiting` to `handed`, and in the same transaction
hands the email to the mailer, whose own job does the rest. Who comes second finds nothing waiting.

**Whether it may still go is asked at the end, not at the start.** A buyer who paid a minute ago gets no "we wait for your payment", and one who
pressed the stop link gets no advert that was written before. What was held back stays in the list with its reason.

**The text is not kept**, only the subject. The words of the store, the order and the buyer are all there to write it again, and a second copy of
what somebody bought would have to be erased with them. "Send again" writes a new one, to the address the order has by now.

**The preview and the test show a sample**, although the issue asks for a real paid order. Who writes the texts keeps the storefront and may not
see buyers, and a test of a real order would put one buyer's name and purchase in the mailbox of another person. For the same reason a test goes to
the address of whoever presses, and not to one they type: a shop's page must not be a way to write to strangers.

**A way of a plugin (SMS, chat) is not the mailer's**, so it is called in the job, before the row turns, with the id of the letter as the key a
gateway tells a second try by. A plugin that ignores the key may tell a buyer twice if the node dies between the two; nothing on our side can close that.

**What came back or was opened** is only known to the provider. The mailer does not hear it, so a plugin of the provider says it with
`Mail.heard/3`, and the page shows a dash and not a zero until one does.

**What an email says ships in English only**, by [ADR 0060](0060-an-extension-brings-its-words-in-english-alone.md). The English is the key of a translation of the site, written on
the CMS page Translations, and a plugin's email does the same. A store may still write its own text in each language on the page Emails, and that
wins. Files with our own translations were there first and went: they were a second place to translate, which the CMS did not know of.
