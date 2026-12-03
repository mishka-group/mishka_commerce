Page: Custom fields: the store's own fields and record types
---
Part of #14, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner adds fields that Commerce does not have, on products, variants, orders, buyers and collections (a glaze, a roast date, a delivery window, a trade buyer mark), and record types: reusable records such as a size chart or a care guide that a product picks instead of repeating the text. Each field gets a key that never changes, so the API, imports, emails and the page builder can use it. The page also shows how the fields look on a real record, in the admin and in the shop. It replaces the "metafields" and "custom data" settings of the shop platforms people know.

## Where it sits
- Menu: "Custom fields" under "Extend" (#58).
- Route: `/admin/dashboard/commerce/fields`. The open tab is kept in the URL (`?tab=order`).
- Breadcrumb: "Commerce" (#23), "Extend" (#58), then "Custom fields".
- Opens from it: a plugin chip opens #59 on that plugin; "Open the editor" opens #31 on the picked product; "Open the order" #27, "Open the buyer" #49, "Open the collection" #33; "Open the shop pages" opens #38; "Open the emails" opens #54.
- Opens it: the "Custom fields" card of #31 ("Change"), the filter line of #38, the phone page #69.
- Permission: `admin:dashboard:commerce:extend`.

## What it holds
1. Store pick (`<storepick/>` of #3) for a master in All stores.
2. Header line: "Extra fields on the records of <store>: N fields now. Each one has a key that never changes, so the API, imports, emails and the page builder can use it."
3. Four tiles: Fields (count; "N added on this page" or "on N of 5 kinds of record"), On the shop (fields shown to the buyer; "the buyer reads them"), Translated ("a value in each of N languages"), From plugins (count, with the field names, or "all are of the store").
4. Card with record tabs and the field table:
   - Tabs with counts: Products, Variants, Orders, Buyers, Collections.
   - Under the tabs the line of the tab (for example "One value for each variant, such as a batch or a date.") and "N fields on <records>".
   - Columns: Field and key (name, a "Needed" chip, a "New" chip for one made on this page, the key in monospace), Kind (icon, kind name, the choices on a second line for a Choice), Where it shows (chips in a fixed order: the editor of the record, the shop place of the record, Emails, Filters, API), Added by ("This store" or a plugin chip), Languages (the store's languages, or "Same in every language"), With a value ("N of M", a bar, and "N still empty" in amber for a needed field, else the record word), then four buttons: up, down, change, delete.
   - The rows stand in the same order as in the editor of the record.
   - Foot: "The fields stand here as they stand in the editor. A field is also a column in every import and export of <records>, and a value in the API under its key."
5. Card "Record types" with "New record type": one card per type with its name, "New" chip, key, change and delete buttons, "Its fields" (name and kind chips), "Picked on" (Products, Variants, Collections chips), "N of M products pick one" with a bar, and two buttons: the record count (opens a drawer) and "Add a record". The plugin point `commerce:fields:records` (a record type of a plugin, such as the places a product is sold). A line: a record type and its records are part of the export and the import of the custom fields, and in the API under the key of the type.
6. Card "How it looks": a select of a real record of the tab (products for Products and Variants, the latest orders, buyers with an order, collections), and two panels:
   - Admin panel ("In the product editor", "Variant <label>, in the product editor", "On the order page, for the team", "On the buyer page, for the team", "In the collection editor") with its link. It lists the fields that show in the editor: label, a red star when needed, a language badge per language when translated, the value or "No value yet"; a Yes or no field as a switch. On Products a "Records" part lists each record type with the record the product picks, or "No record picked yet".
   - Shop panel ("On the shop page", "with this variant picked", "At the checkout and in the emails", "On the account page of the buyer", "On the collection page") with its link: a card (name, local name, price, or order total, or order count, or product count), variant chips on Products and Variants, the rows of fields that show to the buyer and have a value (on Orders with where: Checkout, Emails), the picked records, and "Filters of the shop" with the fields that have Filters on.
   - Empty lines: "This store has no product yet." (or order, buyer, collection); 'No field of <records> shows here yet. Switch on "<editor place>" for one.'
7. Card "Kinds of field": Text, Number, Yes or no, Date, Choice, Link, File, and Record, each with a short line and "N fields" or "Not used". Pressing one opens "Add a field" with that kind for the open tab (Record opens "New record type"). The plugin point `commerce:fields:kinds` (a kind of its own, such as a colour or a point on a map), and a note naming the fields that come from plugins.

## Tabs and filters
- Record tabs (above) with the count of fields of each. Default Products.
- No search, no filter: a record kind has few fields. The record select of block 6 only changes the preview.
- Sort: the order of the editor, changed with up and down.

## Forms
**Add a field** (standard form in a drawer; submit "Add the field"). Sub: for the records of <store>; another store has its own fields.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name | text | yes | Up to 40 characters, any language. Unique among the fields of that record: "These records already have a field with this name." |
| Key | text | no | Up to 47. Empty makes it from the name (Glaze to `custom.glaze`). Rule: `custom.` then letters of any language, digits and `_`, starting with a letter, at most 40 signs; unique in the store across every record. Errors name the field that holds the key and suggest one. Never changes after saving. |
| Record | select | yes | Products, Variants, Orders, Buyers, Collections. Starts on the open tab. |
| Kind | select | yes | Text, Number, Yes or no, Date, Choice, Link, File, each with its line. |
| Choices | text | yes, for Choice | Up to 200; a comma between them; at least two: "Write at least two choices, with a comma between them."; each at most 30: "A choice has at most 30 characters." |
| Where it shows | multi choice | yes | The five places, named after the record (Product editor, Shop page, Emails, Filters, API; Order page, Checkout; Buyer page, Account page; Collection editor, Collection page). "Pick at least one place." Starts on editor and API. |
| Needed | toggle | no | "A record cannot be saved without a value." |
| Translated | toggle | no | Only for Text and Choice: a value for each language of the store. |
Save adds the field at the end of its record and opens that tab. Toast "<name> is added to <records>, with the key <key>. No record has a value yet." with Undo.

**Change the field** (drawer; submit "Save"). Sub: the key and the kind stay, so saved values stay readable. Fields: Name, Choices (Choice only; a choice taken out stays on the records that have it), Where it shows, Needed, Translated (Text and Choice). Toast names what changed ("<name> is called X and shows in N places now."), or "Nothing changed in <name>." Undo.

**New record type** (drawer; submit "Make the type").
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name | text | yes | Up to 40. Unique among the types: "A record type with this name is already here."; its key `custom.<name>` must be free in the store. |
| Its fields | key list (name, kind) | yes | 1 to 12 rows: "A record type has at most 12 fields."; name up to 30, unique in the type; kind one of text, number, yes or no, date, link, file (empty is text): "<x> is not a kind. Use one of: ..." |
| Picked on | multi choice | yes | Products, Variants, Collections. Each gets a field of the kind Record with the name of the type, in its editor and the API. |
Toast "<name> is made, with N fields and the key <key>. Add its first record next." with Undo. **Change the record type** is the same form; the key stays; "A field you take out takes its values with it."

**Add a record to <type>** (drawer; submit "Add the record"): Name of the record (required, up to 40, unique in the type), then one field per field of the type: Number (0 to 9,999,999, two decimals), Yes or no (switch), Date (`YYYY-MM-DD`: "A day as year, month and day, such as 2026-12-02."), Link (up to 200, must start with `https://`), File (up to 120, from the media of the CMS), Text (up to 120). Toast "<name> is added to <type>. A product can pick it now." with Undo.

## Actions
- Up and down: move a field in its record; the first and the last say why they cannot move. Toast "<name> now stands before <other>, here and in the editor." with Undo.
- Delete a field: confirm "Delete the field <name>?" with how many records hold a value ("The values are deleted with the field.") and "The key ... stops working in the API, in imports, in emails and on the shop pages." Toast with the count, Undo.
- A field of a plugin: change and delete are pale; pressing says it belongs to the plugin, is changed there and leaves with it, with "Open the plugin" (#59).
- Record count of a type: a drawer with each record and its values, a note that a change shows on every product that picks it, and "Add a record".
- Delete a record type: confirm with the records deleted and the products that lose their pick; the key stops working. Toast, Undo.
- Import / Export: the shared form of #3 (rows found by Key or Id), columns Record, Name, Key, Kind, Choices, Where it shows, Needed, Translated, Added by, Record type, Fields of the type, Records of the type.
- All need `admin:dashboard:commerce:extend`.

## States
- Loading: skeleton tiles and rows.
- Empty tab: "No field on <records> yet", the tab line, "Start with the first one." and "Add a field".
- No record type: "No record type yet. Make one for anything several products share, such as a size chart: you write it once and every product picks it."
- Chips: Needed (amber), New (green), plugin (violet). "N still empty" in amber when a needed field lacks values.
- All stores: the master picks one store; fields belong to one store.
- Error: a key taken, a name taken or a plugin refusal shows in the form; nothing is saved.

## Live
- `commerce:<store>:plugins`: a plugin switched on or off adds or takes away its fields, kinds and record types (for example "Gift note" of Gift notes on orders) and moves "From plugins".
- `commerce:<store>:stock` and `commerce:<store>:orders`: the "With a value" counts and the preview record.

## Rules
1. A key is `custom.` plus at most 40 signs, starts with a letter, and is unique in the store across all five records and the record types. It never changes after saving.
2. A name is unique within its record; a type name within the types.
3. The kind of a field never changes after saving.
4. A Choice has at least two choices, each at most 30 characters; a choice taken out stays on the records that hold it.
5. A needed field stops a record from being saved without a value; records saved earlier are counted as "still empty".
6. Only Text and Choice can be translated; a translated field has a value per language of the store.
7. A record type has 1 to 12 fields; it is picked on products, variants or collections.
8. A field of a plugin is changed only in the plugin and leaves when the plugin is off for the store.
9. Deleting a field or a type deletes its values and stops its key everywhere.

## Data
- Reads: `CustomField` (record, name, key, kind, choices, places, needed, translated, position, plugin), `RecordType` and its records, `Product`, `Variant`, `Order`, `Customer`, `Collection` for the counts and the preview, the languages of the site.
- Writes: `CustomField` create, update (name, choices, places, needed, translated, position), archive; `RecordType` create, update, archive; its records.
- Aggregates: one grouped count of records with a value per field; counts per tab and per kind from the field list itself.

## How to build it
- Shape (#3): gervaz table of fields by record (tabs with counts, cards on a narrow screen); one standard form in a drawer with choice cards for the kind; record types and the preview are a custom template; up and down wait for drag to reorder in #19.
- Values live with each record in a guarded_struct map keyed by the field key; a translated value is a map per language.
- The product editor (#31), the order (#27), the buyer (#49), the collection (#33), the export (#18), the API and the emails read the same field list, so a new field shows in all of them.
- Fields and counts load with `assign_async`; about four queries a load.
- Plugin points: `commerce:fields:kinds` (a plugin adds a kind: its key, label, input and check) and `commerce:fields:records` (a plugin adds a record type); a plugin's own fields come from the same list with their plugin key (`gifts.note`). Saving goes through `commerce:fields:before_save` (a plugin may refuse with a reason).
- Tests: key from names in many scripts, key rule and uniqueness across records, name per record, choices rules, needed counts, translated only for text and choice, reorder with Undo, delete with values, plugin field locked and gone when off, record type limits, record value checks, field shows in #31 and in the export.

## Depends on
- #14; #18 for the export and import; #19 for drag to reorder.
- Pages: #27, #31, #33, #38, #49, #54, #58, #59, #69.

## Decisions taken in the design
- Five records carry fields: products, variants, orders, buyers, collections.
- Seven kinds plus Record; a plugin adds more.
- Keys start with `custom.`, accept any script and never change.
- Record types are on this page, not a page of their own.
- Order is the editor's order, set here with up and down.
- Fields and record types are part of the export and the import, so a store can take the fields of another one.
- Open: the source has no `before_save` point; the name follows the rule of #3.

## Done when
- [ ] A field added here shows in its editor, the shop, the emails, the filters and the API as picked.
- [ ] Key rule, name rule and choices rule refuse with their own words.
- [ ] Up, down, change and delete work with Undo; a plugin field cannot be changed here.
- [ ] A record type is made, gets records, and a product picks one in #31.
- [ ] The preview shows a real record of every tab.
- [ ] Counts of "With a value" match the records.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
