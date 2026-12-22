# Getting paid (lane 2.2)

## The settle gate, for lanes 4.4 and 5.1

1. `Pay.checkout(site_id, asked)` writes the attempt and answers `%{url:, checkout:}`. Keep `checkout.id`; every change
   of the cart gets a new `cart_version`, and `Pay.cart_changed(site_id, cart_id, version)` after commit.
2. An order counts as paid only by `Pay.settle(checkout, payment, %{id:, cart_id:, cart_version:, total:})`, with the
   figures of the order as it is written, inside the transaction that writes it. On any `{:error, _}` write no order.
3. It refuses another store, checkout, provider, key set, currency, amount, cart or version, a payment another order
   has, and one refunded, partly taken, disputed or being given back. `:ok` comes once; after that it is `:already`.
4. Call it on `mishka_pay:payment:changed` and after `Pay.refresh(checkout)` when the buyer returns, in any order and
   as often as you like, and again for an order that is `:held` or `:waiting`. `commerce:payment:accepted` is the third
   moment: a person let the order of an older attempt be placed, as that attempt's cart was.
5. `checkout.key_set == :test` is a test order. Before a parcel or a download ask `Pay.paid_in_full?(checkout)`.
   `Pay.accept/2`, `Pay.give_back/2` and the read `payments_that_need_you` are what "Needs you" shows.

Tax: hand the last answer to `Pay.Tax.calculate/3` once more as the buyer presses the button, and give what it says to
`checkout/2` as `tax:` (`nil` for `{:off, _}`). A way to pay that is live refuses a tax counted with test keys, so by
hand ways cannot be sold while the provider that counts the tax is in test mode.

## The life of a checkout

One row (`Pay.Checkout`) for each attempt to pay a cart. `MishkaCommerce.Pay.Moves` is the only place that
changes its state; `Pay.Settling` decides about money. Both follow these tables, and
`test/mishka_commerce/pay/life_test.exs` plays them in random order.

Rules everything else follows from:

1. A payment's row is born with a reason to look at it (`needs`), and loses it only when an order takes it. The
   database holds this (`needs is not null or order_id is not null`), so a crash anywhere leaves a notice.
2. One attempt of a cart can be paid at a time. A unique index holds this.
3. Every decision locks the cart's attempts, in the order of their ids, then the payment, and reads both again.
4. A state moves only along the arrows below. A late writer changes nothing and reads what is true now.
5. No call to a provider happens in a transaction. What must happen there is written first (`to_close`) and
   done again until it is answered.

### States of a checkout

| State | Means | May become |
|---|---|---|
| `opening` | terms written, the provider has not answered | open, waiting, held, settled, superseded, closed |
| `open` | the buyer can pay | waiting, held, settled, superseded, closed |
| `waiting` | an order is placed, a person marks the money received | settled, closed |
| `held` | an order is placed, the money is held on the card | settled, closed |
| `superseded` | the cart changed, or a newer attempt was made | waiting, held, settled: only when a person accepted its payment |
| `closed` | ended with no payment | the same, only when accepted |
| `settled` | paid in full, for one order | nothing |

### States of a payment (the provider's word) and what each means for an order

| Payment | With no order | With an order |
|---|---|---|
| pending, requires_action | nothing yet; by hand: an order may be placed and waits | the order waits |
| authorized | notice; an order may be placed and is held | held |
| paid | notice until its order is placed | settled |
| failed, canceled | nothing: there is no money | order never settled: checkout closed, notice "the order has no money" |
| partially_refunded, refunded | never settles; a rest of money keeps its notice | stays settled, `paid_in_full?/1` says no |
| disputed | never settles | stays settled, `paid_in_full?/1` says no |

### Reasons on a payment (`needs`), and what a person can press

| Reason | When | Accept | Give back |
|---|---|---|---|
| `no_order` | arrived, its order is being placed. In the list after 2 minutes | yes | yes |
| `superseded`, `closed` | paid on an older attempt | yes | yes |
| `paid_twice` | the cart has an order paid by another payment | no | yes |
| `another_amount`, `another_currency`, `another_key_set`, `another_provider` | not what was asked | no | yes |
| `unknown_checkout` | names a checkout the store does not have | no | yes |
| `not_from_shop` | names nothing of ours, made elsewhere on the same account. Kept, not in the list | no | no |
| `money_gone` | the payment of an order that waited was canceled or failed | no | no; "Put away" |

### Every event, in every state

| Event | opening | open | waiting, held | settled | superseded, closed |
|---|---|---|---|---|---|
| Same attempt pressed again, same terms | asks the provider again, same reference | the page it has is read again; no second one | refused: ordered | refused: ordered | refused: changed |
| Same attempt, other terms | refused: changed | refused: changed | refused: ordered | refused: ordered | refused: changed |
| A newer attempt | superseded, closed at the provider | the same | refused: ordered | refused: ordered | stays |
| The cart changed (`cart_changed/3`) | superseded, closed at the provider | the same | stays: an order has its own snapshot | stays | stays |
| The provider answers our opening | open | stays; if it is another page, that one is closed at the provider | stays; what it opened is closed | stays; what it opened is closed | stays; what it opened is closed |
| The provider is down as we open | stays, the buyer reads a sentence | stays | - | - | - |
| We crash before the provider answers | stays; the next press asks again | - | - | - | - |
| We crash after it, before writing it | stays; a payment on it still names it | - | - | - | - |
| Webhook "paid" | payment written, notice `no_order`; the order is placed; settled | the same | settled when it is its own payment; another one is `paid_twice` | its own: nothing. Another: `paid_twice` | notice `superseded` or `closed` |
| The same webhook again | nothing changes | nothing | nothing | nothing | nothing |
| Webhooks late or out of order | the payment is read again, not taken from the message; an answer asked for earlier never replaces a later one | the same | the same | the same | the same |
| The buyer returns | `refresh/1`: read at the provider, as a webhook would | the same | the same | the same | the same |
| Payment held on the card | notice; order placed: held | the same | stays | nothing | notice |
| The order's payment is canceled or failed | - | - | closed, notice `money_gone` | stays | - |
| Expired at the provider | - | closed | stays | stays | stays, not looked at again |
| No webhook ever came | the next press | looked at every 15 minutes for 3 days | the same | - | the same |
| Provider down as we close it | - | - | - | - | `to_close` stays; tried again every 5 minutes |
| The provider cannot close (PayPal) | - | - | - | - | stays payable there; a payment is a notice |
| Test and live switched | stays on its own keys | stays | stays | stays | stays |
| The provider is disconnected | stays payable | stays payable | stays | stays | stays |
| A person accepts the payment | the order is placed, as if it had just arrived | the same | - | - | the order of what was paid is placed: waiting, held or settled. A newer open attempt is superseded |
| A person gives it back | marked first, so no order takes it; then sent; the same press again sends nothing twice | the same | - | - | the same |
| Two orders for one payment, at once | the first; the other reads `another_order` | the same | the same | the same | the same |
| We crash between the order and the settling | both are one transaction: neither is there, the notice is | the same | the same | the same | the same |

