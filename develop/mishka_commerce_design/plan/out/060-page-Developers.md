Page: Developers: API keys, webhooks and their deliveries
---
Part of #15, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The people who connect other systems to one store make and revoke API keys with only the rights a job needs, add webhooks that call their server when something happens, watch every delivery and send a failed one again, and read the address, limits and a sample of the API. Plugin writers see the server events with the most listeners. It replaces the "apps and sales channels / develop apps" and webhook settings of the shop platforms people know.

## Where it sits
- Menu: "Developers" under "Extend" (#58).
- Route: `/admin/dashboard/commerce/developers`.
- Breadcrumb: "Commerce" (#23), "Extend" (#58), then "Developers".
- Opens from it: an order of a delivery opens #27; the event drawer opens the page of its record (#26, #46, #29, #34, #40, #48, #51, #53); "Plan and usage" opens #63 in Cloud mode; "All N events and the slots, on Extend" opens #58.
- Opens it: the menu, "For developers" on #58 and #59, the phone page #69.
- Permission: `admin:dashboard:commerce:developer`.

## What it holds
1. Store pick (`<storepick/>` of #3) for a master in All stores.
2. Four tiles: API keys (count, with "N keys not used in 30 days", "all in use" or "nothing can call the API"), API calls, 30 days (Cloud: percent of what the plan allows; else about N a day), Webhooks on ("N of M", with "N events of 17 listened to"), Arrived, 30 days (percent of webhook calls answered, with "N of M were lost"; amber when more than 5% are lost).
3. Card "API keys" with "New key". Columns: Key (name, masked key `mc_<store>_••••••••<last 4>`), What it may do (one chip a right; a change right is amber), Made by (person, when), Last used (how long ago, "Not in 30 days", "Not used yet"; and "ends in N days" or "does not end"), Calls, 30 days (count and a bar of its share), Revoke. Empty: "No key opens this store" ("Nothing outside the admin can read or change it."). Foot: a key not used in 30 days is named with advice to revoke it; otherwise that keys are kept as a fingerprint only.
4. Card "Webhooks" with "Add a webhook": one card for each: address, last delivery and answer time, pill, switch; chips of its events; "Arrived in 30 days" (percent of sent, with a bar); "Send a test" and remove. Empty: "No webhook yet". Box "How your server knows a call is real": 1 read the header `X-Mishka-Signature`, 2 sign the body as it arrived with HMAC SHA-256 and the secret of the webhook, 3 compare, and answer 401 when they differ. A note on retries, and that a workflow of Mishka Automation can do the same work without a server.
5. Card "Events you can listen to": the 17 events (code, what happened, how many webhooks listen or "nobody yet"). A press opens a drawer: the record it carries, who listens, a sample body, the headers (`Content-Type`, `X-Mishka-Event`, `X-Mishka-Signature: sha256=...`, `X-Mishka-Try: n of 5`), who gets it in the store, the retry note, and "Add a webhook for it" and "Open <page>".
6. Card "Deliveries": a switch All, Failed (counts). Columns: Event, Order (number as a link, or "Test"), Sent to, Answer (pill "200", "<code>, tried N times", "<code>, no answer" for a test, "200, sent again"), Took, When, and a button "Send again" (a failed delivery of a real order to a webhook that still exists) or "Body". Eight rows; "Show more" adds eight. Foot: older deliveries are in Activity of the CMS, kept for 30 days. Empty: "No delivery yet" ("The next order sends the first one." or "No webhook is on, so nothing is sent.") or, on Failed, "None of the newest failed".
7. Card "The API": pill "JSON:API, version 1", the base address `https://<store host>/api/commerce/v1` with copy, a sample request (the two newest paid orders) and its answer, the limits (calls a minute for each key, records on one page, body of a request, retries of a webhook; in Cloud also the calls of the plan in 30 days), a bar per day of calls in 30 days. Cloud: a meter of the plan's calls with a link to #63 ("At the limit of the plan. Calls are slowed down, never refused in the middle of an order."). Self-hosted: "On your own server no plan counts the calls. The pace for each key is set in the config of the CMS."
8. Card "For plugin writers: events on the server": the six server events with the most listeners in the store (name, when, what a plugin may do, who listens), a link to #58, and the slot `commerce:developers:tools`.

## Tabs and filters
- Deliveries: All (default) and Failed.
- Import / Export: export of the developer settings of one store (`<io1/>`), columns Key, May do, Made by, Last used, Webhook, Events, Delivery, Answer. Never the key or secret.

## Forms
**New API key** (standard form in a drawer; submit "Make the key"). Sub: "For <store>. A key opens this store only, never another one."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name | text | yes | Up to 40, unique among the keys of the store: "A key with this name is already here." |
| What it may do | several | yes | Read orders, Change orders, Read products, Change products, Change stock, Read buyers, Read payouts, Manage webhooks. "Pick at least one thing it may do." Starts with Read orders. |
| When it ends | select | no | In 30 days, In 90 days (default), In 1 year, It does not end. |
| (note) | info | | The key is shown once; Commerce keeps only a fingerprint, not even a master can read it later. |
Save makes the key; toast 'The key "<name>" is made for <store>.' Then a drawer "Copy the key now" shows the key once, its rights and end, and a command to try it, with "I copied it".

**Add a webhook** (standard form in a drawer; submit "Add the webhook").
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Address | text | yes | Up to 200. Starts with `https://` ("so nobody can read the events on the way"), a full address, not on the list already. |
| Events to send | several | yes | The 17 events. "Pick at least one event." Starts with `order.paid`. |
| (note) | info | | Each call is signed with the secret of this webhook, shown once after adding. |
Save adds it switched on; toast "The webhook to <host> is added. Send a test to see that it answers." with Undo; then a drawer "Copy the secret now" shows the signing secret once.

## Actions
- Revoke: confirm 'Revoke the key "<name>"?' (its calls of 30 days and last use; "Whatever holds this key gets the answer 401 from now on. The other keys of <store> go on working. This cannot be taken back."), button "Revoke the key". Toast "The key "<name>" is revoked. Make a new key for what still needs one." with no Undo.
- Webhook switch: off "gets no more events. What happens meanwhile is not sent later."; on again. Undo.
- Send a test: one test event of the first event of the webhook; the result becomes the newest delivery; refused when the webhook is off.
- Remove a webhook: confirm (events, calls; its secret stops working; past deliveries stay). Toast with Undo.
- Send again: sends one failed delivery again; refused when the webhook is off.
- Body: the event drawer with the body of that delivery.
- Copy the base address.
- All need `admin:dashboard:commerce:developer`.

## States
- Loading: skeleton tiles and tables.
- Webhook pills: Answers (green), New (blue), Fails often (red), No answer (red), Off (grey).
- Key tile colours: amber for a key not used in 30 days, green for a new one.
- A delivery to a removed webhook shows "(removed)" and offers only "Body".
- Store admin: their store only.
- All stores: the master picks the store; a key never opens more than one store.

## Live
None of the topics of #3 carries deliveries. Open below.

## Rules
1. A key opens one store only.
2. A key is shown once; only its fingerprint is kept.
3. A revoked key gets 401 at once; the other keys go on.
4. A key that ends stops on its day.
5. A webhook address is `https://` only.
6. Every call is signed with HMAC SHA-256 of the body and the webhook secret; the secret is shown once.
7. A call without a 2xx answer in 10 seconds is tried again, up to 5 times in 24 hours, with a longer wait each time.
8. Events that happen while a webhook is off are not sent later.
9. Limits: 600 calls a minute for each key, 100 records on a page, a body up to 1 MB.
10. On Mishka Cloud calls over the plan are slowed, never refused in the middle of an order.
11. An action that sends money, an email or buys a label has one confirm and no Undo. A revoked key is the same: it asks once, ends with "This cannot be taken back." and has no Undo.

## Data
- Reads: `ApiKey` (name, last 4, rights, made by, last used, ends, calls), `Webhook` (address, events, on), `WebhookDelivery` (event, order, answer, time, tries), `Order` for links, the plan meter of #63 in Cloud mode, `MishkaCommerce.Events` for the server events.
- Writes: `ApiKey` create and revoke (hash only), `Webhook` create, switch, remove (secret sealed), `WebhookDelivery` on a test or a resend.
- Aggregates: calls per key and per day of 30 days; sent and lost per webhook; listeners per event.

## How to build it
- Shape: tabs of tables (keys, webhooks, deliveries) with the new key and webhook forms in a drawer; the event drawer and the API card are custom parts.
- Each card with `assign_async`; deliveries are a stream, eight at a time.
- About five queries: keys with their call counts, webhooks with sent and lost, deliveries page, events listened to, calls per day.
- Deliveries are Oban jobs with the retry rule; "Send again" queues one job.
- Keys are checked by the JSON:API of the CMS; the rights become `admin:api:commerce:<area>` style names (Open below).
- Plugin point `commerce:developers:tools`: a plugin adds a tool (a console, a client generator, a call log); it gets `%{site_id}` and returns a component.
- Tests: key shown once and stored hashed, unique name, rights enforced on the API, revoke gives 401 and has no Undo, expiry, https only, signature checked on a test server, retry count and wait, no catch-up while off, resend, one store per key, Cloud slows and does not refuse.

## Depends on
- Stage #15; #19 for tabs of tables and export; #20 for the JSON:API rights of an extension.
- Pages: #27, #58, #59, #63, #69.

## Decisions taken in the design
- Eight rights, reading and changing kept apart.
- Keys end in 90 days by default.
- Webhook events are the same 17 as the "when" of #57.
- Retries: 5 times in 24 hours.
- Deliveries are kept 30 days, older ones in Activity.
- Open: the page shows sections, not tabs; say whether tabs are kept.
- Open: how the rights map to the CMS's API permission names.
- Open: a live topic for deliveries (none in #3).

## Done when
- [ ] A key is shown once, works only on its store and only for its rights.
- [ ] A revoked key gets 401 at once.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo. Revoking a key is the same.
- [ ] A webhook gets a signed call that a test server checks.
- [ ] A failing webhook is tried again 5 times and its delivery can be sent again from the page.
- [ ] A webhook switched off gets nothing and nothing is sent later.
- [ ] Deliveries list newest first, eight more each press.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
