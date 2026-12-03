Page: Customers: everyone who bought
---
Part of #12, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner and the support team see everyone who bought from the store or signed up, sorted into groups that fill themselves. They find a buyer by name, email, city or tag, tick buyers to tag them, email them or merge two accounts of the same person, and add a buyer who ordered by phone or at a market. A buyer is a user of the CMS with the role Buyer: the shop keeps no second list of people.

## Where it sits
- Menu: entry "Customers" of the Commerce group (no count). Segments (#50) sits under it.
- Route: `/admin/dashboard/commerce/customers`. Group, email filter, sort and search are kept in the URL.
- Breadcrumb: "Commerce" (opens #23), then "Customers".
- Opens from it: a row opens One customer (#49); the "N segments" button opens Segments (#50); the toast after "Add customer" opens the new customer (#49).
- Opens it: the group rows of Segments (#50) open it filtered by group; the bottom bar and "More" of the phone (#64, #67).
- Permission: `admin:dashboard:commerce:customer`.

## What it holds
1. Head line: in one store "Everyone who bought from <store> or signed up. Press a row to open a customer."; in All stores "The buyers of all 3 stores. Each store keeps its own customers; money is in USD." (the store count is counted).
2. Five stat tiles, each number slides when it changes:
   - Customers: count of `Customer` rows, with "N new in 30 days" under it.
   - Come back: percent of buyers with more than one order.
   - Worth over time: what one buyer spends in all, on average.
   - Average order: over 30 days.
   - Take emails: percent of buyers who agreed to the newsletter.
3. Six group cards, each a filter with its count and its rule: Everyone, Best buyers, Returning, New, At risk, No order yet. The picked card is outlined.
4. Plugin point `commerce:customers:groups` under the cards: a group of its own, such as members of a loyalty club.
5. One card with saved views, a toolbar, a bulk bar and the table:
   - Toolbar: search, Emails select, Sort select, and on the right "N customers, $X spent in all." for the current filter.
   - Bulk bar (dark, shows when a row is ticked): "N customers ticked", Add a tag, Email them, Merge the two (only with exactly two ticked), Clear.
   - Columns: tick, Customer (avatar, name, the name in the store's own script when there is one, email), Lives in (city, country), Store (only in All stores), Orders, Spent (with "X credit" under it when the store credit is not zero), Last order ("never" for none; red for At risk), Group (pill, the first tag, "+N" for the other tags), a mail icon (green "Takes emails", grey "No emails").
   - A blocked or erased buyer is shown faded. An erased one reads "Name, email and addresses are removed" and "Removed".
   - Footer: "Showing N of M." with the total of the store, and "Show more" (12 more each press).
6. Card "How a group fills itself": the five rules, and "Your own groups, with rules like ... come with Segments."
7. Card "A buyer is a user of the site": one account, the permissions of the CMS, their data stays in your database.

## Tabs and filters
- Group cards: Everyone (default), Best buyers, Returning, New, At risk, No order yet. A pick resets paging and the ticks.
- Search "Search a name, email, city or tag…": name, local name, email, city, country, tags; case insensitive.
- Emails: Emails: everyone (default), Takes emails, No emails.
- Sort: Spent most first (default), Bought last first, Most orders first, Name, A to Z, Newest buyer first. Spent is compared in one currency in All stores.
- Saved views (#3): "Everyone" plus three ready ones: "Best buyers who take emails", "At risk, can be emailed", "New, newest first".
- Nothing found: "No customer matches". With a search: Nothing fits "text". Try part of a name, an email or a city. Without: "Nobody is in this group right now." Button "Show everyone" clears search, group and emails.

## Forms
**Add a customer** (drawer, standard form; submit "Add the customer"). Sub: someone who ordered by phone or at a market; they become a user of the site with the role Buyer and can set a password later.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name | text, 60 | yes | Such as Ada Whitfield. |
| Email | text, 120 | yes | "This does not look like an email address." Checked only inside the store the customer is made in (in All stores, the store picked in the form): "<Store> already has a customer with this email. The same email can be a customer of another store." |
| Store | select | yes, All stores only | "A customer belongs to one store." |
| City | text, 40 | no | Empty takes the city of the store. |
| Tag | text, 24 | no | Such as Market. |
| They agreed to get emails | toggle, off | no | "Tick it only when they said yes. The date and your name are kept as proof." |
Save creates the CMS user with the role Buyer, the `Customer`, and the consent with date and actor when ticked. The list jumps to Everyone, newest first. Toast: "<name> is a customer of <store> now." with "Open".

**Add a tag** (drawer; submit "Add the tag") to the ticked buyers: Tag, text 24, required, "One tag at a time, without commas." A tag of spaces is empty. Toast: "\"<tag>\" is on N customers." with Undo.

**Merge two customers** (drawer, standard form; submit "Merge", busy "Merging…"). The same form as on #49. Sub: "In <store>. One buyer is left, with everything you move over. The other sign-in stops working. This cannot be taken back."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| (note) | info | | The usual case: once as a guest, once with an account. |
| Which one stays | choice cards | yes | Each card: email, "bought as a guest" or "has an account", order count. Default: the one with an account. |
| What moves over | multi choice | no | Orders, Addresses, Notes and tags, Store credit (all on). "What you leave out is deleted with the other account." |
| Email that is kept | segmented | yes | Of the one that stays (default) or of the other one. |
| Name that is kept | segmented | yes | Of the one that stays (default) or of the other one. |
| (note) | info | | Both addresses get an email by the CMS mailer; the merge goes to Activity. |
Save fires `commerce:customer:before_merge`, then moves what was picked. The form is the only confirm. Toast: "<email> is merged into <name>, with N orders. Both got an email." with "Open" and no Undo.

## Actions
- Import / Export (#3), columns: Name, Email, Address, Country, Orders, Spent, Last order, Takes emails, Tags, Note, Store credit, Tax number, No tax; import matches by Email or Id.
- "N segments": opens #50. "Add customer": opens the form.
- Press a row: opens #49. Tick a row, or the head tick for every shown row.
- Email them: a draft in Emails (#54) to the ticked buyers who agreed; the toast says how many are left out, or "None of them agreed to get emails, so no email is written."
- Merge the two: refused with a toast when one is erased ("An erased person cannot be merged...") or they are of two stores ("...A customer belongs to one store, so they stay two.").
- Permissions: the page, the tag and the email need `...:customer`; merge needs `...:customer` too.

## States
- Loading: skeleton rows when the group changes.
- Empty store: the shared empty state of #3 with "Add customer" as its one action (the page has no text of its own for it).
- Group pills: Best buyer (green), Returning (blue), New (amber), At risk (red), No order yet (grey).
- Store admin: one store, no Store column, no Store field.
- All stores: Store column, the Store field in the form, money in USD at today's rate.

## Live
- `commerce:<store>:orders`: a paid or refunded order moves Orders, Spent, Last order and the group of its buyer, the tiles and the group counts. A new buyer slides in at the top when the sort is "Newest buyer first".
- In All stores the master listens to every store.

## Rules
1. A buyer is in one group, checked in this order: 0 orders: No order yet; 7 or more: Best buyers; 2 or more and none for 45 days: At risk; 2 or more: Returning; 1: New.
2. A group is worked out by Commerce with every order; nobody sorts by hand.
3. A customer belongs to one store. An email is unique per store: the same email may be a customer in two stores. Two buyers of two stores cannot be merged.
4. An erased buyer cannot be merged and keeps a row for the books without name, email or address.
5. Merge keeps one buyer; the left-out parts are deleted with the other account; the other sign-in stops working.
6. A tag is one word group without commas, 24 characters at most, and is added once per buyer.
7. Consent is kept with its date and the admin who ticked it.
8. Spent is after refunds; money in minor units with its currency.
9. An action that sends money, an email or buys a label has one confirm and no Undo. A merge emails both addresses, so it has no Undo.

## Data
Reads: `Customer` (name, local name, email, city, country, tags, consent, blocked, erased, store credit balance), `Address`, the CMS user.
Writes: `Customer` and the CMS user (add), `Customer` tags, merge (`Order`, `Address`, `CustomerNote`, `StoreCredit` move to the one that stays).
Aggregates: orders count, spent, last order at, average per `Customer`; group as a calculation; the tile numbers and the six group counts in one grouped read.

## How to build it
- mishka_gervaz table on `Customer`: streams, async read, `:load_more` of 12, filters as read arguments, `url_sync`, bulk actions, a Store column only for a master. Head tiles and group cards wait for "head cards above a table" (#19); saved views and export wait for #19.
- One read `:list_for_admin` loads the aggregates in the same query; the group counts and tiles in a second async grouped read. Two queries a load.
- Add customer: gervaz standard form in a drawer on a `Ash.DataLayer.Simple` form resource that creates the CMS user and the `Customer` in one transaction.
- Merge: an Ash action `:merge` that fires `commerce:customer:before_merge` (payload: the two customers, what moves, the actor; a plugin may refuse), then sends both emails through `MishkaCmsCore.Mail` and is written to Activity.
- Plugin point `commerce:customers:groups`: a plugin returns a group (key, label, rule text, a filter on the read).
- Tests: each group rule with its edges (7 orders quiet 45 days is Best), search fields, every sort, combined filters in the URL, add with an email used in the same store (refused) and in another store (allowed), tag without commas, merge across stores refused, merge of an erased refused, what moves and what is deleted, master Store column, tenant isolation, permission denied.

## Depends on
- #12; #9 for orders; #8 for carts; #3.
- Pages: #49, #50, #54, #23.
- #19 (head cards, saved views, export).

## Decisions taken in the design
- Five fixed groups plus "Everyone", the same words as Segments.
- Best buyers wins over At risk for a buyer with 7 orders.
- Merge is a bulk action of exactly two ticked rows, and a button on #49.
- Paging adds 12 rows per press.
- The store credit is shown under Spent, not as its own column.
- An email is unique per store: "Add a customer" checks only the store it adds to, and the same email may be a customer of another store.
- Open: no `commerce:<store>:customers` topic exists in #3; the page moves on the orders topic only.

## Done when
- [ ] The tiles and the six group counts match the rows they filter.
- [ ] A buyer's group follows the rule order, tested at 1, 2, 7 orders and 45 days.
- [ ] Search, group, emails and sort combine and stay in the URL.
- [ ] Add customer makes a CMS user with the role Buyer, refuses an email the same store has, and accepts one another store has.
- [ ] Merge moves only what was ticked, refuses two stores and an erased buyer, and sends both emails.
- [ ] A paid order moves its buyer's row without a reload.
- [ ] A master sees the Store column and the Store field in All stores.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
