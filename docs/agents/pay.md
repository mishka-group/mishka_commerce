# The pay area

For whoever changes `lib/mishka_commerce/pay/` or calls it from the checkout, the orders or the returns. Why it is built
so: [ADR 0020](../adr/0020-a-payment-settles-only-its-own-stored-attempt.md) and
[ADR 0031](../adr/0031-a-person-decides-and-a-job-asks-the-provider.md). Every state and every event, in tables:
[the handoff](../handoffs/2026-12-22-getting-paid.md).

## Where things are

| You look for | It is in |
|---|---|
| What other lanes call | `pay/pay.ex` (`MishkaCommerce.Pay`) |
| One attempt to pay, and the only place that changes its state | `pay/checkout.ex`, `pay/moves.ex` |
| Which money belongs to which order | `pay/settling.ex` |
| Opening a checkout at the provider | `pay/opening.ex` |
| The job that brings money to its order | `pay/driving.ex`, trigger `:drive` of `pay/payment.ex` |
| The job that asks the provider when no message came | `pay/tending.ex`, trigger `:tend` of `pay/checkout.ex` |
| Paid, given back, owed | `pay/figures.ex` |
| Money given back, and the cap | `pay/refunding.ex`, its shape on the payment `pay/going_back.ex` |
| Money no order has, sent back by the job | `pay/sending_back.ex` |
| Why a provider did not do it, by name and in words | `pay/trouble.ex` |
| What was bought, as an attempt keeps it | `carts/snapshot.ex` |
| A store's keys and mode | `pay/connection.ex`, `pay/keys.ex`, `pay/hooks/credentials.ex` |
| Which of the store's ways to pay, in which order | `pay/way.ex`, `pay/ways.ex`, the plugin kind `plugin/pay_way.ex` |
| Tax | `pay/tax.ex`, `pay/tax_registration.ex` and its job `pay/tax_placing.ex`, the plugin kind `plugin/tax_service.ex` |
| Whether a provider is ready, and what is missing, in words | `pay/setup.ex` |
| The sums of the last 30 days | `pay/report.ex`, the action `:report` of `Payment` |
| The rows of the pages that have no table of their own | `pay/provider_row.ex`, `pay/way_row.ex`, `pay/heard_row.ex` |
| The pages | `live/admin/dashboard/{payments,payment_provider,tax}/`, their words in `parts/pay/` |
| The sample stores | `pay/samples.ex` |
| The provider's messages | `mishka_commerce_web/controllers/webhook_controller.ex`, `pay/hooks/` |
| A provider that answers as we tell it, for tests | `lib/mishka_commerce/test/provider.ex`, `test/support/bank.ex` |

## The calls others use, and what they promise

- `Pay.checkout/2` asks for the money of a cart. The same attempt asked twice opens one page. It keeps its own frozen
  copy of what is bought: write the order from `MishkaCommerce.Carts.Snapshot.of(checkout)`. Make one with
  `Snapshot.builder/1`, which refuses amounts that do not add up. Its total and its tax have to be the `total:` and the
  `tax:` that are asked for, or the checkout is refused.
- Every amount here is a `%Money{}`: `total:` of a checkout, the figures, a refund, the tax. A payment has one `currency` and its
  amounts as numbers, as mishka_pay keeps it: read them by `Pay.amount/1` and `Pay.refunded/1`; its `fee` is an amount already. A refund on the payment
  (`going_back`) keeps its amount as `Amount.kept/1` wrote it. Compare with `Amount.same?/2` and `Amount.compare/2`.
- `Pay.checkout_order/3` asks for what an order still owes, never for more, one attempt at a time.
- `Pay.cart_changed/3` and `Pay.order_changed/2` end what asks for something else by now. Call them after commit.
- `Pay.settle/3` is the gate: an order counts as paid only by it, and says so once. It belongs in the transaction that
  writes the order, and is the only one here that does.
- `MishkaCommerce.Pay.Placing` is the behaviour of the module that writes orders. Its `place/2` runs many times, also at once.
- `Pay.figures/3` and `Pay.paid_in_full?/1` say how an order stands. Ask them; keep no copy.
- `Pay.refund/3` never gives back more than is left. The same `reference` is the same refund.
- `Pay.accept/2` and `Pay.give_back/2` run as the person in `actor:`. `give_back/2` only decides and asks no provider: the
  job `:drive` sends it, and the row says how it stands (`given_back_at`, `give_back_trouble`). The same call once more is
  "Try again". It asks for the permission of refunds beside that of payments.

Every one that asks a provider raises inside a transaction. Every `{:error, sentence}` can be shown to a person.

## What must stay true

1. No money is without an order **and** without a notice. The database holds it (`money_has_an_order_or_a_notice`).
2. A cart becomes one order, and a payment settles one attempt, its own.
3. Lock the cart, then its attempts by id, then the payments by id. Everybody, orders and carts too.
4. Nothing asks a provider in a transaction. Write what has to happen, and let a job do it until it is answered.
   A page asks none in an event either: it writes the decision, or uses `start_async` for a question that changes nothing.
5. A message is only a hint: the row at the provider is read, and an older answer never replaces a newer one.
6. Money of another store on the same account is kept as information. It is never accepted and never given back here.
7. A test payment is no sale, and no figure counts it.
8. A key is sealed when it is saved and is never in HTML, a log, an export, the event log or a job.

`test/mishka_commerce/pay/life_test.exs` plays random runs against 1, 2, 5 and 6 (`LIFE_RUNS=200` for more), and
`at_once_test.exs` runs the races on real connections. When you add an event or a state, add it to both and to the tables.

## The pages

- A page asks for its rows and sums by the domain (`pay_provider_rows`, `pay_way_rows`, `payment_report`,
  `payments_that_need_you`, `tax_places`) as the person who looks. It counts nothing itself.
- A page reads again at most once a second (`Shared.Paced`), and hands its report to the rows it draws
  (`context: Report.known(report)`). Each of its tables still makes one report when it reads its own rows.
- A switch, an offer and a move have an Undo (`Parts.Pay.Asked.take_back/3`), which leaves what somebody changed since.
- What moves money or changes the mode asks first (`Ask`), and reads the row again as that person when it is confirmed.
- A provider that was connected before still has its keys, so "Connect" only turns it on again.
- "Used by" names other stores, so it is read only for a master, and as the master they are (`site_id: nil`), also when
  they picked one store.
- The payment step is drawn in the language the shop is written in, not in the reader's.
- No text of a provider is shown: `Setup`, `Parts.Pay.Words` and `TaxTry` have the sentences.
- Where a plugin joins: the lists `commerce:provider:methods` and `commerce:tax:services`, the places
  `commerce:provider:side` and `commerce:tax:buyers`. A provider itself joins mishka_pay, and is on the page by that.

## Traps

- `enforce: true` on a guarded `sub_field` is passed on to every field in it. Ask for the list in the `main_validator`.
- A generic action has no rows, so a policy with a filter raises on one. The area's policies ask `Checks.OwnStore` there.
- The listener of `mishka_pay:payment:changed` is stopped after 5 seconds and its answer is dropped. Do nothing in it but
  start the job.
- `Trouble.certain?/1` is about the ask, not about the money: after a "certain" no to a refund that may have been sent
  before, read the payment and `list_refunds` again (`Refunding`), or a refund that was made is called refused (mishka_pay #84).
- A declined card does not end an attempt: the buyer's page is still open.
- A payment by hand is `:pending` until a person marks it. An order may be placed on it; nothing is paid.
- Ask what a provider can do (`MishkaPay.Provider.capable/2`, `Keys.by_hand?/1`), never for its name.
- The keys of a connection are one shape, `Pay.Keys` or the provider's own, built in `FittingKeys` before they are sealed. The
  columns are maps because a plugin's provider has fields we do not know.
- The attempts of a disconnected provider stay payable and refundable: its keys are kept.
- mishka_pay 0.0.4 on Hex has no by hand provider. What needs the newer one asks for it when it compiles
  (`MishkaPay.Ash.Resource.Kinds.kinds/0`), so the package builds with both.
- Dialyzer says functions of mishka_pay do not exist: the PLT is older than the sibling. Remove
  `_build/test/dialyxir_*.plt.hash` and run it once more.
- A spec that reads a few fields of a row says so with an open map, `%{:going_back => map(), optional(atom()) => any()}`.
  `%{going_back: map()}` is closed: no row fits it, and dialyzer calls every caller dead.
- A test that commits for real uses `MishkaCommerce.Test.AtOnce` in a module with `async: false`.
