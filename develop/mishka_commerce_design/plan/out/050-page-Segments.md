Page: Segments: groups of buyers that fill themselves
---
Part of #12, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner saves a group of buyers as a few conditions, such as "two orders or more and nothing for 60 days", and sees who fits right now. A segment holds no list of names: a buyer who fits is in, one who stops fitting is out. From a segment the owner makes a discount only for it, emails it through the CMS newsletter, or exports it. Cart reminders and Mishka Automation use segments too.

## Where it sits
- Menu: entry "Segments" under "Customers" (#48).
- Route: `/admin/dashboard/commerce/segments`. The picked segment and the sort are kept in the URL (`?seg=<id>`).
- Breadcrumb: "Commerce" (#23), "Customers" (#48), then "Segments".
- Opens it: the "N segments" button of #48; the segment line of a discount on #51 and #52; the phone (#67).
- Opens from it: a "Used in" chip opens One discount (#52) or the cart reminder on Abandoned carts (#40); "Make a discount for them" opens Discounts (#51); a member row opens One customer (#49); a group row of the split card opens #48 filtered by that group; "The emails of the shop" opens Emails (#54).
- Permission: `admin:dashboard:commerce:customer`.

## What it holds
1. Head line: "Saved groups of the buyers of <store>. Each one fills itself; press a row to see who is in it now." In All stores it says a segment is made for every store or for one.
2. Four stat tiles: Segments (with "N in use by a discount or a cart reminder"); Buyers in a segment (buyers in at least one, "of the N buyers counted here"); Can be emailed (of them, agreed to email); Largest segment (its size, name and share of all buyers).
3. Card "Saved segments" with a search, a sort switch and the table. Columns: Segment (name, note or "No note"), Who is in it (the conditions joined by "and"), Store (All stores only; "Every store" or a store), Buyers now (count, a bar and the percent of all buyers), Agreed to email ("N of M", or "nobody yet"), Used in (one chip per discount or cart reminder, "in N stores" when the same code repeats; "Not used yet"). The picked row is marked. 12 rows, then "Show more" (12 more). Footer: "Showing X of N segments" (with "that fit the search" while searching) when there are more than 12 or a search is typed, then "Counted from the N buyers of <store> on Customers, with an order or only signed up." The tiles and counts stay those of every segment.
4. The picked segment card:
   - Name, note, "Rename", a delete button.
   - "Is in it when" with one chip per condition, and the store chip in All stores.
   - Four figures: Buyers now (percent of all buyers), Spent together, For each buyer, Agreed to email ("N said no" or "everyone said yes").
   - "What to do with them": Make a discount for them, Email them, Export. They are faded with the tip "Nobody is in this segment yet" when it is empty.
   - "Used in" chips, or "Nothing yet. A new discount can be only for this segment: pick it in the form on Discounts."
   - Members table, the ones who spent most first, 8 at a time with "Show more". Columns: Buyer (avatar, name, email), Store (All stores), Orders, Spent, Last order (one store only), Group pill, mail icon.
   - Empty: "Nobody is in this segment right now", "It waits for a buyer where <conditions>. The first one who fits shows here without anyone doing a thing.", button "See all customers".
5. Card "Ideas for a next segment": up to four ideas not saved yet, each with its live count and its condition: Three orders or more, Bought in the last week, Bought as a guest, Said no to email, and in one store Big spenders (spent more than three average orders). A press opens the form filled in.
6. Card "How all buyers split": a bar of the five groups of #48 for all buyers and one for the picked segment, then a row per group (Buyers, In the segment) that opens #48 on that group.
7. Card "What a segment can look at": the eight fields and their kind (Orders: a number; Money spent: an amount of money; Average order: an amount; Days since the last order: a number; Group: one of the five groups; Tag: a word; Agreed to email: yes or no; Bought as a guest: yes or no). Plugin point `commerce:segments:fields`: a field to group by, such as loyalty points or a birthday. A line says a Mishka Automation workflow can start when a buyer joins or leaves a segment.

## Tabs and filters
- Sort switch: Largest first (default), In use first, A to Z.
- Search "Search a segment by name…": matches the name; typing goes back to the first 12.
- Nothing found: "No segment is called like that", "None of the N segments has \"text\" in its name.", button "Clear the search".
- Empty page: "No segment is saved" with "New segment". No segment picked: "Start with one group" with "New segment".

## Forms
**New segment** (drawer, gervaz standard form; submit "Save the segment"). Sub: the segment is counted from the buyers at once, and again with every order.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name | text, 40 | yes | Unique in the store: "A segment with this name is already here." |
| What it is for | text, 90 | no | Such as "Ask them for a review". |
| Store | select, All stores only | yes | Every store (default) or one store with its currency. "Money is not the same in every store. Pick one store for a segment about money." |
| Conditions | segmented | yes | One (default), Two, Three. "A buyer is in the segment when all of them hold." |
| Look at (per condition) | select | yes | The eight fields above. |
| How | select | yes | Orders: is over, is under, is. Days, Money spent, Average order: is over, is under. Group: is, is not. Tag: has the tag, does not have the tag. Yes or no fields: is yes, is no. |
| Number | number | yes | For Orders and Days: whole, 0 to 9,999. |
| Amount in <currency> | number | yes | For money fields: 0 to 100,000,000 in the money of the store, decimals by the currency. |
| Group | select | yes | The five groups with their rules. |
| Tag | text, 24 | yes | "One tag, without commas." |
| (live count) | info | | "N buyers fit all of these conditions right now." or "Nobody fits right now. The segment fills by itself when a buyer does." |
| (note) | info | | A segment holds no list of names; a discount or a reminder reaches the buyers who fit on that day. |
Save writes the `Segment` and picks it. Toast: "\"<name>\" is saved. N buyers fit right now." with Undo.

**Rename the segment** (drawer; submit "Save the name"): Name, text 40, unique. Same name: "The name stays ..." Toast with Undo: "\"old\" is called \"new\" now."

## Actions
- Import / Export (#3) of the segments: Name, What it is for, Condition, Store, Buyers now, Agreed to email, Used in; import matches by Name or Id.
- Ask Automation (#3, #22): "Describe the buyers in your own words" (a new segment as a draft with its rules and count) and "Suggest segments worth having" (draft segments, none used until accepted).
- New segment; an idea card opens it filled.
- Press a row: picks it into the card below (no new page).
- Delete: refused while a discount or a cart reminder uses it, with a toast naming them and a link to the first. Otherwise a danger confirm "Delete \"name\"?" saying only the saved group goes and the buyers and orders stay; toast with Undo.
- Make a discount for them: opens #51; refused with a note when nobody is in it.
- Email them: a drawer "Who gets it" (in the segment, agreed to email, left out, sent from), the first five names, a note that the newsletter keeps the list in step and every letter has a way to say no; "Write the letter" opens a draft in the CMS newsletter. Refused when nobody agreed.
- Export: `segment-<name>.csv` of its members, "Preparing…" while it runs; refused when empty.
- Permissions: all `...:customer`.

## States
- Loading: skeleton rows and a skeleton card.
- Nothing fits a new segment: the live count line turns amber.
- Store admin: one store; every segment is of that store.
- All stores: a Store column, the Store field, money shown in one currency; a segment for every store counts the buyers of all of them.

## Live
- `commerce:<store>:orders`: counts, bars, figures and members move as orders change who fits.
- `commerce:<store>:carts`: a cart reminder that names a segment moves its "Used in".

## Rules
1. A segment is up to three conditions, all of which must hold.
2. A buyer with no order never fits a "Days since the last order" condition.
3. A money condition needs one store; an amount is in the money of that store.
4. Tag conditions compare without case.
5. A segment in use by a discount or a reminder cannot be deleted.
6. Deleting a segment deletes no buyer and no order.
7. An export and an email reach only the buyers who agreed to email; an export carries the email only of those.
8. Membership is read at the moment it is used: a discount or reminder reaches the buyers who fit that day.

## Data
Reads: `Segment` (name, note, conditions, store), `Customer` with its aggregates, `Discount` and `CartReminder` that name a segment.
Writes: `Segment` (create, rename, delete).
Aggregates: per segment the buyers now, agreed to email, spent; the group split; the tiles, in one grouped read over the matching buyers.

## How to build it
- mishka_gervaz table on `Segment` (search on name, `:load_more` of 12) with the members as a second gervaz table; the conditions as a gervaz key list of up to three rows; the live count is a read argument run on change (debounced).
- A condition becomes an Ash filter on `Customer` aggregates, so a count is one query; the page loads the segments and their counts in one grouped read, the picked members in a second async read.
- Export: an Oban job writes the file and tells the admin through `MishkaCmsCore.Notify.deliver/2`.
- Plugin point `commerce:segments:fields`: a plugin returns a field (key, label, kind, and how it filters `Customer`).
- Automation: trigger events `commerce:segment:joined` and `commerce:segment:left` (proposed names), fired by an AshOban job that compares who fits after each order. Ask Automation jobs as listed above (#22).
- Tests: search by name and its empty state, Show more by 12, the footer count, every field and "how", three conditions together, days with no order, money needs one store, unique name, delete refused when used, delete keeps buyers, counts equal members, export only consenting emails, All stores counting, tenant isolation.

## Depends on
- #12; #9 (orders feed the aggregates); #8 (cart reminders).
- Pages: #48, #49, #51, #52, #40, #54.
- #22 (Ask Automation and the joined/left triggers), #19 (export of rows).

## Decisions taken in the design
- A segment is conditions, never a stored list.
- Up to three conditions, joined by "and" only.
- Eight fields to look at; more come from plugins.
- A row picks the segment into a card on the same page; there is no page per segment.
- A master may make a segment for every store; money conditions need one store.
- The list is searched by name and paged 12 at a time; the tiles keep counting every segment.
- Open: a segment "for every store" has no single `site_id`, against "every row belongs to one store" (#3, plan rule). Say whether it is one row per store or a master-only row.
- Open: to fire joined and left, Commerce must keep who fitted last time; the design keeps no list.

## Done when
- [ ] A segment of "bought twice, nothing since 60 days" counts the right buyers.
- [ ] The live count in the form equals the count after save.
- [ ] A segment used by a discount cannot be deleted; an unused one can, and the buyers stay.
- [ ] Email and export reach only buyers who agreed.
- [ ] A money condition with "Every store" is refused.
- [ ] Counts move when an order changes who fits, without a reload.
- [ ] Search by name finds a segment, "Show more" adds 12, and no match shows "Clear the search".

<!-- design-pictures:start -->
<!-- design-pictures:end -->
