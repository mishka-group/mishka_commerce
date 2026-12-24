# Mishka Commerce

A shop inside a Mishka CMS site: one install, many stores, each with its own payments. The tenant words
are the host's own (`mishka_cms` `GLOSSARY.md` and `AGENTS.md`); they are repeated here so no one
guesses. The Commerce words are the ones the plan (#1), the shared design (#3) and the page issues use.

## Tenants

**Site**:
One tenant, served on its own host; every tenant resource here carries `site_id`.
_Avoid_: tenant (in UI text), workspace, account, organization

**Master user**:
A user with no `site_id` (`MishkaCmsCore.Accounts.Helper.master_user?/1`); it reaches every site,
limited by its permissions, and signs in at `/auth?master_user=true`.
_Avoid_: admin, superuser, root, global user

**A colleague**, **the platform's team**:
What a page calls whoever did something, when they have no name and the reader may not see their email: somebody of the
reader's own store, and a master or somebody of another store (`MishkaCommerce.Resources.Calculations.DoneBy`).
_Avoid_: unknown user, admin, master (to a store's staff)

**Site user**:
A user with a `site_id`; it reads and writes only its own site, whatever it holds.
_Avoid_: tenant user, local user, customer (a customer is a buyer)

**Global record**:
A row with no `site_id` on a resource that allows it, seen by every site next to its own rows
(`Preparations.SiteWithGlobals`) and written only by a master user. Commerce plans none.
_Avoid_: shared record, default record, system record

**Extension**:
A package the host installs and wires through Mishka Installer; Mishka Commerce is one.
_Avoid_: module, app, add-on

**Hook**:
A `use MishkaInstaller.Event.Hook` module: it registers on a Mishka Installer event and adds or
changes behaviour without touching the code that fires the event.
_Avoid_: plugin (for one hook module), callback, listener

## Stores

**Store**:
One site of the CMS with Commerce on it: its own products, orders, buyers, payment keys, languages and
currency.
_Avoid_: tenant, shop account

**All stores**:
What a master sees when no store is picked: every list gains a store column, and money is shown in one
currency at today's rate. A change is always made in one store.

**Shown currency**:
A currency a visitor may read prices in, at a typed rate or a plugin's. The order is still charged in the
store's own currency.
_Avoid_: second currency, payment currency

**Exchange rate**:
What one unit of the store's currency is in a shown currency. A **typed rate** is the seller's; a **given
rate** is a plugin's. Bare "rate" is a delivery price.

**Neat price**:
A shown price after rounding to one without odd cents, when the store asks for it.

**Switch of the store**:
A choice on the Settings page that Commerce follows by itself (on, off or a number). In the code a
`Store.Rule`; the word "rule" on a page is a rule of #57.

**Set-up tile**:
One line of the card "Set up elsewhere": where another part of the store stands, and the way to its page.

**Your texts** and **fixed texts**:
What a seller writes (a product's name), kept with the store and live at once; and the words Commerce ships
with, in the site's Gettext catalogue, live with the next build.

**Store admin**:
A site user who runs one store and has no store switch.

**Plugin**:
What a store switches on or off on the Extend page (#58): it adds columns, cards, order steps, rates,
providers and the like. One that is off leaves no part on any page.
_Avoid_: app, add-on

**Moment**:
A question or a notice, as the pages Extend and Developers say it to a person: when a plugin is asked or told.

**Outward event**:
What a webhook is told, in a name of its own (`order.paid`). It is not the name inside Commerce, which may change.
_Avoid_: event alone, where both are meant

**Webhook**:
An address of another system the store calls when something happens. What payment providers send to us is an inbox event.

**Delivery** (of a webhook):
One call to that address, with its tries and its answer. A parcel is never called so on the page Developers.

**API key**:
What an app of the store shows to be let in, with a list of what it may do. It is shown once.
_Avoid_: token, access key

**Slot**:
A named place on a page that a plugin fills, `commerce:<page>:<place>` (`commerce:order:side`).
_Avoid_: hook (the module that fills it)

**Event**:
A name Commerce fires through Mishka Installer. `commerce:<record>:before_<verb>` runs before
something happens and its answer is read; a past tense (`commerce:order:placed`) only tells.

**Plan**:
What a store on Mishka Cloud pays for, with its limits as meters (#63). A self-hosted store has no
limits.

## Catalogue

**Product**:
What a store sells, with texts per language, photos, options and variants (#30, #31).

**Option**:
A choice a product offers, such as size or colour; its values make the variants.

**Variant**:
One sellable version of a product, with its own SKU, price, cost, barcode, weight and stock.

**Set**:
A product made of other products. It has no stock of its own: it sells what its parts allow, and an
order of it holds the parts. Its resource is `Bundle` in the plan (#5).

**Part**:
A variant in a set, with how many of it one set holds (`Bundle`). In code, a part of a product is also
any row its save writes: a text, an option, a photo.

**Address**:
The end of a product's link, one in each language (`slug`). One it had before, while it was live, is a
**former address** and leads to the new one.

**Product kind**:
What a line of a product is once it is paid: goods in a parcel (`physical`), or what a plugin hands out
and can take back (ADR 0013).
_Avoid_: product type (the type is the store's own word, such as Drinkware)

**Draft** (of the editor):
The rows of a product as they are typed, before one save sends them all. A product nobody can buy yet is also a
draft, by its status.

**Kept edit**:
What a person typed in the editor and did not save, kept for that person alone and offered when they come back
(`KeptEdit`). It never holds a key or a password.
_Avoid_: autosave (nothing of the product is saved)

**Hold on a variant**:
What keeps a variant from being taken off, such as an open order (`Catalogue.Holds`).

**Collection**:
A group of products with a page on the site, kept **by hand** (a person picks them and their order) or
**by rule** (every live product that fits is in it).

**Rule of a collection**:
One thing a product must be to be in it, such as a price under an amount: a field, how it is compared and a value (`CollectionRule` is
a plugin's own). Whether a product has to fit all of them or any is the collection's `match`.
_Avoid_: condition (that is a segment's), rule alone where the Rules page (#55) could be meant

**Kept fact**:
What a product would have to work out of its variants and their stock, and keeps instead: whether it is **sold out** and its
least price (`Catalogue.OnSale`). It is written with the change that moves it.
_Avoid_: cache (nothing is ever late)

**In no collection**:
A live product that buyers find by search alone.

**Custom field**:
A field a store adds to its records on the Custom fields page (#56). It has a **key** and a **kind** that never change, and a name that does.
**Deleted** it shows nowhere and the records keep their values, until it is deleted for good.

**Record type**:
Records of a shop's own kind, such as size charts, with fields of their own. A product picks one of its records.

## Stock

**Stock**:
How many units of a variant a store has, per place (#34).

**On the shelf**:
Every unit that is there: to sell plus held.

**Held**:
Units open orders have taken and that are not shipped yet.

**Pre-ordered**:
Units sold before they came. The next ones that come in are theirs.
_Avoid_: backorder

**To sell**:
What a buyer can order now: on the shelf minus held minus pre-ordered, never below 0. A set: what its parts allow.

**Low from**:
The number from which down a variant counts as low (`low_from`). 0 turns it off.
_Avoid_: threshold, reorder point

**Place**:
Where stock is kept (a shop, a store room): `Location`. Each store has the **Shop**, its main place, which parcels
leave from first.
_Avoid_: warehouse (a plugin's), location in words a seller reads

**Stock move**:
One line of the stock log. Every change of a number is a stock move, never an edited number.

**Batch**:
Units on their way to a place, expected first and received later.

**Back in stock request**:
A buyer who wants one email when a sold out variant is back. **Asked** until the owner of the address confirms, then
**waiting**, then **told**.

**Mailbox**:
What a store knows of an address it writes to, by its hash: whether its owner stopped the emails (`Store.Mailbox`).
_Avoid_: suppression list, unsubscribed

**Letter**:
One message to one person: an email, or the same by a way of a plugin. It is a row before anything is sent, and says how it went (ADR 0051).

**Needed**, **advert**:
What an email is to its reader. One of the order is **needed**: the seller is asked once more before it stops. An **advert** is one the
buyer did not need: it goes only to who said yes, with a link that stops it.

**Pre-order**:
Selling a sold-out variant with a ship-by date and a cap; the other answers are to stop, or "tell me
when it is back".

## Orders

**Cart**:
What a visitor has picked and not paid (`Carts.Cart`), of a browser or of an account. It holds stock only from the press to pay.
_Avoid_: basket, bag, session.

**Line** (of a cart):
A variant and how many of it, with no price: a price is asked when it is shown and when it is paid (`Carts.CartLine`).

**Press**:
One thing a buyer does to their cart. It answers the whole cart as it is then (ADR 0070).

**What was seen**:
A short name for the sum a page showed and all it is made of. A press to pay sends it, and pays nothing else (ADR 0071).

**Page of the thanks**:
Where a buyer lands after paying. It knows them by their session, never by its address (ADR 0072).

**Abandoned cart**:
A cart that was left, listed with the step it stopped at; the **reminder rule** of the store may mail
its buyer (#40).

**Checkout**:
The step where a cart is paid, hosted or embedded by mishka_pay. A paid checkout becomes an order
exactly once.

**Order**:
What a buyer placed, with its lines, payment, delivery, documents and timeline (#27).

**Order flow**:
The list of steps an order of a store goes through, kept as data: a store renames and adds steps, and a
plugin adds its own (#28).
_Avoid_: order status list (the list is not fixed)

**Step**:
One stage of the order flow, with who does it and a target time.

**Step that is off**:
A step a store took out, or one of a plugin that is off. Its row and its place stay, and orders on it go on to the next step.
_Avoid_: deleted step

**First name** (of a step):
The name a step came with, in the reader's language. A store's own name stands in its place until it is taken off.

**Waits**:
An order waits at the last step it reached, until it reaches the next. One that ended, was given back whole or is a test waits nowhere.

**History** (of an order):
What happened to it, line by line, each with who did it. Lines are only added.

**Named customer**:
The customer an order names by `customer_id`: the account that is signed in, or the one a person of the store picked. An email
somebody typed names nobody. The order keeps which of the two it was (`named`).

**Late money**:
Money that arrives for an order after it was cancelled. It is not the order's, and a person gives it back.

**Missing** (of an order):
What of its total never came. An order that is paid in part goes no further until a person who works on payments lets it go on.

**Test order**:
An order paid with test keys: marked, with a number of its own row (`KC-T0001`). It holds no stock and counts in no number.

**Credit note**:
The numbered document a refund makes beside the invoice.

## Delivery

**Fulfilment**:
The work between a paid order and its hand-over: pick, pack, wait for the courier, shown as lanes (#44).

**Shipment**:
One parcel of an order, followed to the door (#45). The pages say parcel. An order may have several, and it follows them (ADR 0100).

**Hand over**:
The parcel leaves the store: the courier takes it, or the buyer does with their pickup code. It is the moment its pieces leave the shelf.

**Opened again**:
A packed parcel that was taken apart before it left. It counts for nothing any more, and its pieces are to pack.

**Scan**:
One thing a courier or a person said of a parcel, with its moment and place: `Delivery.TrackingEvent`.
_Avoid_: status update

**Slow parcel**:
One on the road of which nothing was heard for the days the store set. The code says quiet.

**Pickup code**:
The digits in the email "ready to pick up" by which a buyer proves that the parcel is theirs.

**Shipping zone**:
A group of countries with its own rates (#43). A country is in one zone of a store at a time. "Every other country" is a member too.

**Rate**:
What delivery costs in a zone: flat, by weight, by what the cart comes to, or free from an amount. A plugin can bring a kind.

**Carrier**:
Who takes the parcel. A carrier with live rates comes as a plugin. The design also says courier.

**Pickup**:
A buyer collects the order at a pickup place of the store; it never needs a label.

**Local delivery**:
The store brings the order itself, by postcode or distance.

**Offer (of the delivery)**:
One line a buyer may pick at the delivery step, with its price and its `key`. Worked out for a cart, kept nowhere until it is chosen. Not a discount's offer.

**Estimate (of the delivery)**:
What a buyer who said no country reads, worked out for one at home. It cannot be chosen.

**Usual box**:
The box whose weight is added to every cart, so a price by weight is right.

## Returns and money

**Return**:
What a buyer asks to send back from their order page: decided, received, then refunded (#47).

**Refund**:
Money given back for an order, to the way it was paid or as store credit. It is final.

**Provider**:
A payment provider of a store (#35), reached only through mishka_pay, with a test and a live set of
keys.
_Avoid_: gateway

**Payout**:
What a provider sends from the store's sales to its bank, less refunds and fees (#53).

**Platform fee**:
The share Mishka Cloud takes of the payments it moves; none on cash or bank transfer.

**Store credit**:
What a store owes a customer, kept by Commerce as a ledger and not at the provider, spent at the next
checkout.
_Avoid_: gift card (that is a plugin)

**Final action**:
A change that cannot be taken back (a refund, an erase, a label bought, a key revoked): its confirm says
so and it has no Undo.

## Buyers and offers

**Customer**:
A buyer of one store: a guest known by an email, or one with an account, tied to a CMS user (#49). The same
person in two stores is two customers, and neither store learns of the other.
_Avoid_: site user, client

**Guest**:
A customer with no account. An account takes their row once its email is proven, and never by typing it.
_Avoid_: anonymous, visitor (a visitor has not ordered)

**Consent**:
The answer a customer gave to one kind of news (emails, text messages): yes or no, when, where, and the
words they saw. Nothing is sent without a yes.
_Avoid_: subscription, opt-in

**Block**:
The checkout takes no order from this customer's email or address. It is lifted by one press.
_Avoid_: ban, disable

**Segment**:
A group of customers saved as conditions, not as names: who fits is in, who stops fitting is out (#50).

**Discount**:
An offer of a store: a **code** a buyer types, or an **automatic** one every cart that fits gets (#51). When all it was for
is deleted it **gives nothing**, until somebody picks something or says it is for everything.
_Avoid_: coupon, voucher, promotion

**Single codes**:
Many codes of one discount, made at once, each for one order. They share a prefix, and count as that one discount.
_Avoid_: batch, bulk codes

**Use**:
One discount on one order. It is taken when the order is placed and given back when the order is cancelled.
_Avoid_: redemption

**Given away**:
What buyers did not pay because of a discount, the free delivery with it.

**Merge**:
Two customer records of one store made into one, with everything of both. It is final. The other record stays
as a pointer to the one who stays.

**Erase**:
A buyer's name, email and addresses are removed and the orders stay for the books. It is final.

## Running the store

**Rule**:
When something happens, if a condition holds, then do something, for one store (#57). A **built-in rule**
is a switch that lives on another page and is listed there too.
A **run** is what it did once, for one record. To **try it out** is to count what it would have done, and does nothing.
_Avoid_: workflow (that is Mishka Automation's)

**Report**:
A saved choice of what to count and how to split it, over the numbers the Overview uses (#25).

**Saved view**:
The filters and the order of a list kept under a name, for oneself or for every admin of the store. A
master who looks at All stores keeps views of that look, which no store sees.

**Needs you**:
What waits for a person (orders to ship, low stock, returns, a failed payout): one list, on the Overview
and in the bell.

**Draft**:
What Mishka Automation hands back for a job Commerce named. Nothing changes until a person accepts it
(#22).

## Building it

**Area**:
One part of Commerce with its own folder, resources, pages and tests (catalogue, stock, orders and so
on). Shared files only fold what the areas give (ADR 0003).
_Avoid_: module, context

**Kept secret**:
A key or a password a record already holds. A page says only that there is one, or that it cannot be read
any more and must be typed again.
_Avoid_: saved password (in code), masked value

**Meanwhile**:
What a person is told when somebody else saved the same record while their form was open: the other
value, and the choice to keep theirs or take it.
_Avoid_: conflict, stale record (in UI text)

**Lane**:
One builder's piece of a wave in `docs/plan/build-order.md`, with the files it owns.

**Place**:
A slot seen from the code: the name `commerce:<page>:<place>` mapped to a page part of the core
(ADR 0001). The admin's word stays slot.

**Plugin kind**:
A list a plugin adds to (rates, carriers, product kinds, report kinds, import formats), as a contract
module with its contract test case.
_Avoid_: provider (that is a payment provider), driver

**Product kind**:
What a product is once its line is paid. `physical` is built in; any other is a plugin kind that
delivers the line, ends its access on a refund and shows the buyer what they got (ADR 0013).
_Avoid_: product type (the design's "type" is this), digital product (one kind among others)

**Question**:
An event named `before_<verb>`: its answer is read, and a plugin that fails refuses the action.

**Notice (of Commerce)**:
An event in the past tense: it tells what happened and nothing is read back. Not the CMS notice a
person gets in the notification centre.

**Store profile**:
The one row of a store's own facts: currency, time zone, legal name, state, counters. Its plain
switches are core settings (ADR 0010).

**Key set**:
One of a store's two sets of provider keys, `test` or `live`.
_Avoid_: slot (a slot is a place on a page), environment

**Way to pay**:
What a buyer picks at the checkout: a card, PayPal, cash. A provider can bring several. The store switches each and says
the order (`Pay.Way`).
_Avoid_: method, gateway (a page says "way to pay")

**Check the connection**:
Asks the provider whether the saved keys work and whether it knows the store's address. No money moves.
_Avoid_: test event, ping

**Place** (of tax):
A country, or a region of it, the store collects tax in, told to the tax service (`Pay.TaxRegistration`).

**Attempt**:
One try of a buyer to pay a cart as it was, a row of `Pay.Checkout`. A changed cart or a newer attempt replaces it.
_Avoid_: session, payment intent.

**What was paid for**:
The frozen copy of a cart on its attempt, a `MishkaCommerce.Carts.Snapshot`. The order is written from it, never from the cart as it is later.

**To settle**:
To decide that a payment is the money of an order (`Pay.settle/3`). Only a stored attempt can say so.

**Hold**:
Units a checkout has taken for a short time; it becomes "taken" when the order is placed, or is given
back when it expires (ADR 0006). "Held" on the Stock page counts both.
_Avoid_: reservation, lock

**Snapshot**:
The priced state of a cart at one moment: lines, discounts, delivery, tax, total. An order is placed
from it, never from what the browser sent.

**Visitor key**:
A random value the CMS keeps in a visitor's session and hands to a page's blocks; a guest's cart is
found by it (ADR 0002).
_Avoid_: cart token, session id

**Shop block**:
A kit component of Commerce (`commerce-<name>`) that the page builder places on a shop page.
_Avoid_: widget (that is a dashboard card)

**Day total**:
The money numbers of one store for one day, moved in the same transaction as the order (ADR 0011).

**Sales**:
What buyers paid, with tax and delivery, less what went back to them, each on the day it moved (ADR 0090).
_Avoid_: revenue, turnover, income

**Document**:
An invoice or a credit note: a number and a frozen copy of what it says.

**Ready set**:
A named list of permissions (shop manager, packer, support, bookkeeper) Commerce gives a CMS user
until the CMS has named roles.
_Avoid_: role (in code; the page may say role)

**Sample world**:
The three stores of the design (US dollar, yen with tax in the prices, dirham right to left), seeded
in development so a page can be compared with its board.

**World**:
What a test goes through as one pipe: its stores, the people in them and the things it made
(`MishkaCommerce.Test.World`).

**Price grid**:
The variants as a sheet to type prices, the shelf and the status in, saved together or not at all when a cell is wrong or
was changed by somebody else meanwhile.
_Avoid_: bulk editor, spreadsheet

**Move** (of a product):
A change of its status that a press does, with an Undo that takes back only that change.
_Avoid_: transition

**Press**:
One press of a button that moves money. It has an id of its own, so the same press sent twice moves the money once.
_Avoid_: request, click

**How far** (`stage` of an order):
Placed, paid, packed, shipped or delivered: what a step of the store's own flow stands for, kept on the order for lists and counts.
_Avoid_: status, fulfilment state

**Late money**:
Money that came for an order that needs none any more. It waits in "Needs you" and on the page of the order until a person gives it back.
_Avoid_: orphan payment

**Paper**:
A document of an order: the packing slip, or one a plugin gives (`MishkaCommerce.Plugin.OrderDocument`).
_Avoid_: attachment, file

**Stand-in**:
A test's own function in the place of something outside: a plugin's answer, a payment provider.
_Avoid_: mock, fake

**Story**:
A world, and later an order, as text line by line, printed when a test fails.

**Pieces page**:
Every table template and form template on sample rows, in development and tests only.
_Avoid_: kitchen sink, styleguide

**Gate**:
What decides, for one reader, what a table shows and which of its events run
(`MishkaCommerceWeb.Templates.Gate`).

**Block** (of the shop):
A component of the page builder that draws something of the shop, such as a list of products. It asks and draws, and decides
nothing.
_Avoid_: widget, section

**Page of rules**:
A page of the site the law or a buyer asks of a shop: refunds, privacy, terms, delivery. The admin page calls them "Policy pages".
_Avoid_: legal page

**Run** (of a file):
One export or one import of a list, from the moment a person asks until its file is deleted.
_Avoid_: job (that is what does it), batch (that is stock on its way)

**Try**:
An import that says what it would do and writes nothing. "Bring it in for real" does it with the same file.
_Avoid_: dry run, preview

**Map** (of a list):
How the records of one list become rows of a file, and the rows records.

**Item**:
A product as the shop shows it to one visitor, with every word and price already worked out.

**Product feed**:
A file of the products other sites read, made ahead by a job.
_Avoid_: export (that is a file a person of the store takes)

**Tag** (of another company):
A script of an analytics or an advertising company, brought by a plugin, that waits for a visitor's yes.
_Avoid_: pixel; and a product's tags are something else

**Design bar**:
The dark "DESIGN VIEW" bar and the "Boards" button of the design. Test tools of the design, never
built.
