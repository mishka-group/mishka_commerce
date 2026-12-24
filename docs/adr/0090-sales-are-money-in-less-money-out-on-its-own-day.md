# Sales are the money that came less what went back, each on its own day

Every number of money on a page, in the bell and in a report comes from `MishkaCommerce.Numbers`, over `DayTotal` and `HourTotal`
that move in the transaction of the order (ADR 0011). This says what they count, because four pages had four answers.

- **Sales** = what buyers paid (with delivery and tax, after the discount) less what went back to them. Money counts on the day it
  moved. This replaces "without tax when prices add tax" of the plan: a seller compares the number with what their provider paid
  in, and the tax stands beside it as a number of its own (`tax_total`).
- **A refund is of the day it is given.** Yesterday's sales, once told, do not change. An order that is given back whole also
  leaves the count of the orders sold on its own day, since the store sold nothing with it.
- **A day is the store's**, by its time zone, and so is an hour. The hour is kept as `day` and `clock` 0 to 23, not as a moment:
  the bars of a day are 24 on the two days of the year that have 23 and 25 hours.
- **Currencies are never added up**, not for a master on All stores either (#23 asked for US dollars there): a sum at today's rate
  would change yesterday's sales each day. The store's own currency stands first, on All stores the one with the most orders.
- **A test order moves nothing.**
- **A total is read as the person who asks.** The policies of the rows are in the grouped query, so a sum tells nobody more than the
  rows would.

## How the pages of money stand on the same rows

- **Live view (7.1)** reads `Numbers.hours/1` and `Numbers.today/1`, and hears the areas `orders` and `payments` as the Overview does.
- **Reports** read `Numbers.span/2` for any measure of `DayTotal`. A new measure of a day is one more column there, moved by
  `Orders.Changes.Sells` and counted again by `Numbers.Rebuilding`. A split that no day total has (a product, a country) is a
  grouped read through `Numbers.Helpers.Scope.query/3`, as `Numbers.places/3` is.
- **Payouts** bring fees. They are of the day the provider took them, so they are a column of `DayTotal` moved by the payout's own
  transaction, and "what the store keeps" is then sales less that column. Until then no page says a profit.

## Considered options

- Sum the orders at each look. Refused: a year of a busy store is hundreds of thousands of rows for a card, on every page load.
- A materialised view. Refused: it is refreshed whole and lags behind the order it counts.
- Refunds on the day of the order. Refused: a closed month would go on changing.
