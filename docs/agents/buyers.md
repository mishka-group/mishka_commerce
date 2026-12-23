# Buyers: for an agent who changes it

Customers, addresses, consent, notes, tags and store credit, and the pages Customers and One customer.
Code: `lib/mishka_commerce/buyers/`. Pages: `lib/mishka_commerce_web/live/admin/dashboard/customers/` and `customer/`, parts in
`lib/mishka_commerce_web/parts/buyers/`. Decisions: ADR 0012, 0021, 0022, 0023. Current.

## What others call

All in `MishkaCommerce.Buyers`, as the system.

| Call | Promise |
|---|---|
| `enter/3` | the customer of what a buyer typed, made when there is none |
| `open_account/2` | the customer of a signed-in person. Only a confirmed email claims one |
| `blocked?/2` | whether an order may not go on. Ask before the order is placed |
| `credit/1`, `spend_credit/3`, `refund_as_credit/4` | the balance in minor units, and a line of the ledger. Call the last two in your transaction |
| `agreed?/2`, `agree/4` | consent, with the words that were shown. The only thing a campaign asks of a customer |
| `ids/1` | a customer and all who were merged into them |

A `my_` function of the domain is a signed-in buyer's own.

## What must stay true

- **Nothing of a buyer is in the event log** (ADR 0012), a log line, telemetry, a broadcast or an address of the admin.
  Broadcasts carry ids alone. A search is a name or an email, so it is never in the page's address nor a saved view.
- **The balance is the sum of its lines** (ADR 0023) and the customer's row is its lock. Lock the customer after the
  order, never before.
- **A merge moves everything and is final** (ADR 0022). A resource with a `customer_id` listens to `customer_merged` of
  `Buyers.Signals`, in an action no person can run, and adds its line to `Buyers.Merge.moves/2`, which the window shows.
- **A customer that is erased or merged away takes no change** (`Changes.StillHere`), and a list of customers leaves
  them out.
- **The email of a customer with an account is the account's**: the staff cannot change it.
- **An email is kept in one spelling**, the domain in ASCII letters. Ask with `Buyers.Helpers.sought/1`, show with
  `Buyers.Helpers.readable/1`. `Buyers.Spellings` mends the rows from before and names two customers of one mailbox.
- **News needs a yes and an address that is not quiet**: `Buyers.agreed?/2` and `Store.Mailboxes.quiet?/2`.

## Traps already met

- `force_change_attribute` drops a value equal to the one first read, so a tag taken off with an old row stayed. Give the
  locked row's value first, as `Changes.Tagged` does.
- An aggregate of `Customer` on All stores needs `multitenancy :bypass`; the relationship keeps it to its own row.
- `ms-*` on a `<bdi>` follows the direction of the name in it. Put the margin on a `span` round it (`Columns.Person`).
- `buyers/_helpers.ex` holds a lock, a balance and telemetry beside its pure functions. That is not the skill's shape for
  a helper; put no more of them there.

What a plugin or another lane draws on these pages: [admin-pages.md](admin-pages.md), "Customers and One customer".
