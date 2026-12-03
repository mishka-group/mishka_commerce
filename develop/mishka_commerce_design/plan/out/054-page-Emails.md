Page: Emails: the emails the store sends, per language
---
Part of #14, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner sees every email the shop sends to a buyer by itself (about an order, a payment, a return, a cart or an account), switches each one on or off, reads it as the buyer will in each language of the store, changes its text, sends a test, sets who the emails come from and checks that the mail domain is proven. Team notices are set here too, but they go through the notification centre of the CMS. Newsletters and campaigns are not part of Commerce: the page points to the plugin or the workflow that does them. It replaces the "notifications" settings of the shop platforms people know.

## Where it sits
- Menu: "Emails" under "Storefront" (#38).
- Route: `/admin/dashboard/commerce/emails`.
- Breadcrumb: "Commerce" (#23), "Storefront" (#38), then "Emails".
- Opens from it: "The order in it" opens #27 on the sample order; "Open Extend" opens #58; "Open in Automation" and "Open Automation" open Mishka Automation (#59 on its plugin); "Open the notification centre" opens the CMS's; "Change the design" opens the email in the page builder of the CMS.
- Opens it: the Emails tile of #55, the set-up step "Send from your own address" of #62, the mail toasts of #51 and #52, the pickup card of #42, the "Emails" box of #24, Segments #50, Languages #39, the field preview of #56, the phone page #68.
- Permission: `admin:dashboard:commerce:storefront`.

## What it holds
1. Store pick (`<storepick/>` of #3) for a master in All stores.
2. Header line: "N of M emails are on, in N languages. N sent in the last 30 days."
3. Four tiles: Sent, 30 days ("for N orders"), Opened (percent of the emails that arrived, weighted by what was sent), Most opened (its percent and name, or "no email is on"), Did not arrive (count and percent, "wrong or full mailboxes").
4. Card "What the shop sends" ("Each email goes out in the language of the order. Press one to see it on the right."), columns Email, 30 days, Opened, and a switch. Rows in groups; each row has an icon, the name, when it goes, the count sent (or "off"), the opened percent, and its switch. The picked row is marked.
   | Group | Emails (when they go) | On by default |
   | --- | --- | --- |
   | Orders | Order confirmed (right after the payment); We wait for your payment (bank transfer and pay-at-a-store orders); Your parcel is on its way (with the tracking link); It has arrived (when the courier reports it) | all on |
   | Money | Your refund is sent; The payment did not work (link to pay again, good for 24 hours) | on |
   | Returns | Your return is approved (with the label) | on |
   | Carts | You left something, 1 hour; Still thinking, 24 hours; A small thank you, 3 days (with a code if one is set) | on, on, off |
   | Buyers | Welcome (after the first order, with a code for the next); How do you like it? (seven days after delivery, only with the plugin Product reviews, marked with its puzzle mark) | on |
   | Other moments, counted from the first one sent | Ready for pickup (only when pickup is on, #42); It is back in stock (to buyers who pressed "Tell me"); Pay for the change to your order (payment link); Your data file (a copy of the buyer's data); Store credit was added | on |
   The newer five show 0 sent and no opened percent until the first one goes. A line under the list: the numbers are the last 30 days of the store, and an email that is off is not sent and nothing else changes.
5. Band "With Mishka Automation each email is a workflow": change when it goes, add a wait or a condition, or send it on another channel; without Automation the emails go out as listed. Button "Open in Automation".
6. Card "Notices for your team": four switches that go to the notification centre of the CMS, where each person picks email, the bell or both: A new order (to the people who pack), A product runs low (under the line set on its page), A buyer asks for a return (with the reason and the photos), A dispute or a failed payout (to the owner of the store). All on. Button "Open the notification centre".
7. Card "Newsletters and campaigns": "Not part of Commerce. Commerce sends the emails above: about an order, a cart or an account, to the one buyer they are about." Two rows: "A newsletter is a plugin" (such as the newsletter of the CMS; it writes only to buyers who said yes at the checkout) with "Open Extend"; "A campaign is a workflow of Mishka Automation" (for example one email to buyers who did not order for 90 days, stopping for a buyer who orders again) with "Open Automation", shown only when Automation is on in the store. The plugin point `commerce:emails:campaigns`.
8. Preview card (right): the email name and language tabs (names, or codes when the store has more than three). A warning when the text is not written in that language: "Not written in <language> yet. The buyer gets the <main language> text." Then the email as the buyer sees it: from name and address, subject (the heading, and the order number for an order email), the store logo and name, the heading, the greeting with the first name in the language's own form, the text with `{name}` and `{days}` filled in, the lines of a real paid order (name, quantity, total) with the order number and total (not for back in stock, data file and store credit), the button in that language, the foot ("Questions? Answer this email."). An Arabic text runs right to left. Buttons: "Change the text", "Change the design", "The order in it".
9. Card "Who it comes from" with "Change": Name, Address, Replies go to, Sent by ("The mailer of the CMS"). Three rows SPF, DKIM, DMARC of the mail domain, each with a line and a pill (Passes or Missing); a row opens a drawer with the record (kind TXT, name, value), a note, and "Check again" when missing. The plugin point `commerce:emails:channels` (another channel for the same messages, such as SMS or a chat app).

Header actions: Import / Export, Ask Automation (only when Automation is on), "Send a test".

## Tabs and filters
- Language tabs of the preview: the languages of the store (#39), main first.
- No filter or search: the list is short and grouped. Picking a row changes the preview.

## Forms
**Change the text** (standard form in a drawer; submit "Save"). Sub: "<email>, in <language>. The order, the items and the button are filled in for each buyer."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Heading, also the subject | text | yes | Up to 70 characters. |
| Text | text area | yes | Up to 400. Help: write `{name}` for the buyer's first name; for "We wait for your payment" also `{days}`, the days an unpaid order is kept (#55). |
Save writes the text of that email in that language only. Toast "<email> has a new text in <language>." with Undo.

**Send a test** (drawer; submit "Send the test"). Sub: a real email with a sample order of the store; nothing goes to a buyer.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| To | text | yes | Up to 80; an email address: "This is not an email address." |
| Email | select | no | Every email of the list; starts on the picked one. |
| Language | select | no | The languages of the store; starts on the open tab. |
Toast 'A test of "<email>" is on its way to <address>.'

**Who the emails come from** (drawer; submit "Save"). Sub: buyers see this name and address; answers go to the reply address.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name | text | yes | Up to 40. |
| Address | text | yes | Up to 80; an email address. |
| Replies go to | text | yes | Up to 80; an email address. |
Toast "Emails come from <name> now." with Undo.

## Actions
- An email switch: on or off at once; toast '"<email>" is not sent any more.' or 'is sent again.' with Undo. Turning off "Order confirmed" or "Your refund is sent" asks first: 'Stop sending "<email>"?' ("Buyers expect this email. In some countries the confirmation of an order must be sent.").
- A team notice switch: "<notice>: on now." or "off now." with Undo.
- Check again (DNS drawer): checks the record; toast "DMARC of <domain> passes now." when it does.
- Ask Automation (#3): two jobs, "Write this email in the voice of the store" (reads the pages of the site for the tone; a draft of the text, the sent email stays until saved) and "Translate into the other languages" (drafts in each language, marked "not checked").
- Import / Export: the shared form of #3 with import, rows are emails times languages, columns Email, Language, Heading, Text, Button; an import finds a row by "Email and language".
- All need `admin:dashboard:commerce:storefront`.

## States
- Loading: skeleton tiles, list and preview.
- Off email: grey icon, "off" in the 30 days column, no opened percent.
- Not written in a language: the amber warning and the main language text.
- DNS pills: Passes (green), Missing (amber); the Emails tile of #55 shows "Check DMARC" while DMARC is missing.
- A plugin email (Product reviews) or a feature email (Ready for pickup) is listed only while its plugin or switch is on.
- All stores: the master picks one store; texts and switches belong to one store.
- Error: a test that the mailer refuses shows its reason in a toast; a mailer not set for the store says so (`mail:not_configured`).

## Live
- `commerce:<store>:orders`: the sent counts and tiles move as orders are placed, shipped and delivered.
- `commerce:<store>:plugins`: Product reviews or Mishka Automation on or off adds or takes away the review email, the campaign row, the Ask Automation button and the band.

## Rules
1. Each email goes in the language of the order; a missing text falls back to the main language of the store.
2. A text is saved per email and per language; changing one language leaves the others.
3. An email that is off is not sent; nothing else changes (the order goes on).
4. "Order confirmed" and "Your refund is sent" are turned off only after a confirm.
5. The five newer emails count from the first one sent; they add nothing to the 30 days before.
6. A team notice goes only through the notification centre of the CMS, never as a store email.
7. Commerce sends only to the one buyer an email is about; newsletters and campaigns are a plugin or a workflow, and write only to buyers who said yes.
8. Emails of a store go through the store's own mail provider of the CMS.

## Data
- Reads: `EmailTemplate` (email, language, heading, text, on), `StoreProfile` (from name, address, reply address, unpaid days), a real paid `Order` with `OrderLine` and `Customer` for the preview, the languages of the site, mail deliveries of 30 days from the CMS mailer (sent, opened, failed), the DNS state of the mail domain, the notice settings of `Notify`.
- Writes: `EmailTemplate` (text per language, on), `StoreProfile` (sender), notice switches through `Notify.setting_key/1`.
- Aggregates: sent per email in 30 days from the deliveries tagged with the email (the total is the "Emails, 30 days" number of #62 and #63); the opened share weighted by sent.

## How to build it
- Shape (#3): gervaz table in the MediaGallery template for the list; a standard text form in a drawer with the live preview beside it (a custom template).
- Sending is `MishkaCmsCore.Mail.email/2 |> Mail.deliver/2` with `site_id`, `purpose: "commerce:<email>"` and `about: {Order, id}`, so each email shows in the order's story; the email design is a page of the page builder.
- Before every send Commerce calls `commerce:email:before_send` (a plugin may change the text or stop it with a reason); a stop is written to Activity.
- Plugin points: `commerce:emails:channels` (a plugin sends the same message on another channel; it gets the email, the order and the buyer and returns its deliveries) and `commerce:emails:campaigns` (a plugin adds its newsletter or campaign card).
- Automation: each email is also a step type on `automation:step_types` ("send a store email"), so a workflow can change when it goes; Ask Automation names the two jobs above (#22).
- The list, counts and preview load with `assign_async`; about four queries a load.
- Tests: text per language and fallback, `{name}` and `{days}` filled, right to left preview, switch off stops sending, confirm for the two needed emails, test send to one address only, sender checks, DNS states, plugin email shown only with its plugin, counts equal the deliveries and the meter of #63.

## Depends on
- #14; #9 for orders; #39 for the languages; #22 for Automation.
- Pages: #24, #27, #38, #39, #42, #50, #51, #52, #55, #56, #58, #59, #62, #63, #68.
- Needs: #20 (core: open counts of the mailer, the email design in the page builder, attachments for an invoice).

## Decisions taken in the design
- Seventeen emails in six groups, two of them added by a plugin or a switch.
- "A small thank you, 3 days" is off by default.
- Team notices are four switches here, sent through the notification centre.
- Newsletters and campaigns stay outside Commerce.
- The preview uses a real paid order of the store.
- Open: open rates and "did not arrive" need the CMS mailer to report opens and bounces; the sample uses a fixed 0.6%.
- Open: the menu and #3 call it a "Gallery table"; the page draws a grouped list with switches.

## Done when
- [ ] Every email is listed with its count, opened share and switch; off stops it.
- [ ] A text changed in one language is what a buyer of that language gets; others keep theirs.
- [ ] The preview shows each language, right to left for Arabic, with a real order.
- [ ] Send a test reaches only the address given.
- [ ] Sender change and SPF, DKIM, DMARC states show and "Check again" works.
- [ ] Team notices arrive in the notification centre.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
