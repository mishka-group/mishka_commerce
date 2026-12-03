Stage C10: running the store (emails, settings, custom fields, rules)
---
Part of #1. Needs #9. Pages: #54, #55, #56, #57. What every page shares: #3.

## Goal
The store runs by its own rules, texts and fields.

## Steps
- [ ] Emails: every email the store sends, per language, with a live preview and a test send, through `MishkaCmsCore.Mail` with `about:` so it shows in the record's story.
- [ ] Settings as one tabs form of switches, one store at a time, registered on `settings:register`.
- [ ] Custom fields on products, orders and customers, and record types (reusable records picked on a product); both in the export.
- [ ] Rules: built-in switches by group and the store's own "when, if, then" rules; a rule's "then" can be a signal to Mishka Automation.
- [ ] Events: `commerce:emails:channels`, `commerce:email:before_send`, `commerce:settings:sections`, `commerce:fields:kinds`, `commerce:rules:parts`.

## Done when
- [ ] An email text changed in one language is what the buyer of that language gets.
- [ ] A custom field made on Custom fields shows in the product editor, the export and the API.
- [ ] A rule "when stock is low, tell the buyer team" sends one notice through the notification centre.
