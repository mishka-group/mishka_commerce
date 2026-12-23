# Getting paid (lane 2.2)

## The settle gate, for lanes 4.4 and 5.1

1. `Pay.checkout(site_id, asked)` writes the attempt and answers `%{url:, checkout:}`. `snapshot:` is what is being
   bought, frozen, a `MishkaCommerce.Carts.Snapshot`: **write the order from `Snapshot.of(checkout)`, never from the cart
   as it is by then.** Its amounts have to add up, and its total and tax be the ones asked for, or it is refused. Every change of the
   cart gets a new `cart_version`, and `Pay.cart_changed(site_id, cart_id, version)` after commit. A total of 0 needs no
   `way`, has `url: nil`, and `Pay.place_order(checkout)` places it at once.
2. **Orders are written by one module, `MishkaCommerce.Pay.Placing`**, which the area names in `placing/0`. A job of
   ours calls it until the money has its order; the hook on `mishka_pay:payment:changed` only starts that job, because
   it is stopped after 5 seconds and nobody repeats it. Do not listen there yourself. The page the buyer comes back to
   calls `Pay.refresh/1` and `Pay.place_order/1`, which do the same at once. So `place/2` runs many times, also at once.
3. In it, `Pay.settle(checkout, payment, %{id:, cart_id:, cart_version:, total:})`, with the figures of the order as it is
   written, in the transaction that writes it (`Placing.all_or_nothing/2`). On `{:error, _}` nothing of the order stays.

   | Answer | Means |
   |---|---|
   | `:ok` | paid in full, said once: ship, count, write to the buyer |
   | `:part` | said once: money came, not all of it. The order is there and owes the rest |
   | `:held`, `:waiting` | place the order; the money is held on the card, or a person will mark it received |
   | `:already` | said before: do nothing |

4. `{:refuse, sentence}` from `place/2` when a thing is sold out: who pressed Accept reads it, and Give back stays.
5. `Pay.figures(site_id, order_id, total)` says `paid`, `refunded`, `going_back`, `coming`, `owed`, `to_ask` and `disputed`.
   `Pay.checkout_order(site_id, %{id:, total:}, asked)` asks for what an order still owes, one attempt at a time and
   never for more. After an order's total changed, call `Pay.order_changed(site_id, %{id:, total:})`, after commit.
6. `Pay.refund(payment, money | :all, reference: refund.id)` refuses more than is left. It counts under the payment's
   lock, with what was asked and not answered. The same reference is the same refund, however often it is sent.
7. `checkout.key_set == :test` is a test order. Before a parcel or a download ask `Pay.paid_in_full?(checkout)`.
   `Pay.accept/2`, `Pay.give_back/2` and the read `payments_that_need_you` are what "Needs you" shows.

**The order of the locks, for everybody: the cart, its attempts by id, the payments by id.** Lock your own rows of the cart
and the order before `settle/3`, never after it. `settle/3` is the only function here that belongs in a transaction; what
asks a provider raises in one.

**The samples**: a payment of a sample order has `order_id: Pay.Samples.order_id(site_id, number)`, so give the order of that
number this id.

**For the lane that erases a buyer**: `checkout.snapshot` holds what the order will, an address too.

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
3. Every decision locks the cart (by an advisory lock, since a first press has no row yet), its attempts in the order
   of their ids, then the payments, and reads them again.
4. A state moves only along the arrows below. A late writer changes nothing and reads what is true now.
5. No call to a provider happens in a transaction. What must happen there is written first (`to_close`) and
   done again until it is answered.
6. Money finds its order by a job, not by a message: a payment's `drive_at` is set whenever something is left to do
   (`Pay.Driving`), tried again after 1, 2, 4… minutes and at most 6 hours apart, for as long as it takes.
7. An attempt with `for_order_id` pays an order that is there. It is one attempt of the same cart like any other, and
   settles only while the order still owes it.

### States of a checkout

| State | Means | May become |
|---|---|---|
| `opening` | terms written, the provider has not answered | open, waiting, held, settled, superseded, closed |
| `open` | the buyer can pay | waiting, held, settled, superseded, closed |
| `waiting` | an order is placed, a person marks the money received | settled, closed |
| `held` | an order is placed, the money is held on the card | settled, closed |
| `superseded` | the cart changed, or a newer attempt was made | waiting, held, settled: only when a person accepted its payment |
| `closed` | ended with no payment, or the money of its order was let go | the same: when accepted, or when the money of its own order came after all and the order still owes it |
| `settled` | its money was taken, for one order | nothing |

### States of a payment (the provider's word) and what each means for an order

| Payment | With no order | With an order |
|---|---|---|
| pending, requires_action | nothing yet; by hand: an order may be placed and waits | the order waits |
| authorized | notice; an order may be placed and is held | held |
| paid | notice until its order is placed | settled |
| failed, canceled | nothing: there is no money. A declined card does not end the attempt | order never settled: checkout closed, notice "the order has no money". The order can be paid again |
| paid, a part of what was held | notice; the order may be placed and owes the rest | settled, said as `:part` |
| partially_refunded, refunded | never settles; a rest of money keeps its notice | stays settled, `paid_in_full?/1` says no |
| disputed | never settles | stays settled, `paid_in_full?/1` says no |

The job leaves a disputed or part-returned payment with no order alone, and Accept says why it makes no order of it.
The provider's next word (the dispute is won, say) starts it again.

### Reasons on a payment (`needs`), and what a person can press

| Reason | When | Accept | Give back |
|---|---|---|---|
| `no_order` | arrived, its order is being placed. In the list after 2 minutes | yes | yes |
| `superseded`, `closed` | paid on an older attempt | yes | yes |
| `paid_twice` | the cart has an order paid by another payment, or the order owes nothing more | no | yes |
| `another_amount`, `another_currency`, `another_key_set`, `another_provider` | not what was asked | no | yes |
| `not_from_shop` | names no attempt of this store: another store's, or made elsewhere on the same account. Kept, not in the list, and no refund | no | no |
| `order_ended` | the order was cancelled before the money came. `late_order_id` names it | no | yes |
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
| Expired at the provider | closed | closed | stays | stays | stays, not looked at again |
| The card is declined | stays | stays: the page takes another card | closed, notice `money_gone` | - | stays |
| What hears of a payment dies | the job places the order | the same | the job settles or closes it | - | the notice is there |
| A part of the held money is taken | - | - | settled, `:part`; the order owes the rest | - | - |
| The order costs something else (`order_changed/2`) | an attempt for the order is superseded when it asks for another sum | the same | stays | stays | stays |
| The order is cancelled (`order_ended/2`) | superseded | the same | waiting: closed, and what a person marks as arrived later is `order_ended`. held: the cancel is refused | stays | stays; a payment on it is `order_ended` |
| No webhook ever came | the next press | looked at every 15 minutes for 3 days | the same, then every 6 hours when held | - | the same |
| Provider down as we close it | - | - | - | - | `to_close` stays; tried again every 5 minutes |
| The provider cannot close (PayPal) | - | - | - | - | stays payable there; a payment is a notice |
| Test and live switched | stays on its own keys | stays | stays | stays | stays |
| The provider is disconnected | stays payable | stays payable | stays | stays | stays |
| A person accepts the payment | the order is placed, as if it had just arrived | the same | - | - | the order of what was paid is placed: waiting, held or settled. A newer open attempt is superseded |
| A person gives it back | marked first, so no order takes it; then sent; the same press again sends nothing twice | the same | - | - | the same |
| Two orders for one payment, at once | the first; the other reads `another_order` | the same | the same | the same | the same |
| We crash between the order and the settling | both are one transaction: neither is there, the notice is | the same | the same | the same | the same |

## What the review asked, and what was found

Shown by a failing test on the old code: the hook nobody retries, two stores on one account, a total of zero, an order
that cannot be paid again, the part capture, the attempt closed without a notice, and the actions called directly.

Not shown on the old code, only read there, and tested on the new: Accept after a cart change, two first presses at
once, and a by hand provider of another package. The refund cap passed on the old code when refunds came one after the
other, because mishka_pay checks the provider's sum; the test that matters is two at once, in `at_once_test.exs`.

`InboxEvent.last_error` can hold text of a listener or a provider. A store's admin never gets it: `:latest` leaves it out.

The tests: `life_test.exs` plays random runs in two shops on one account and asks the provider's books, the orders and
"Needs you" (`LIFE_RUNS=200` for more). `at_once_test.exs` runs the races on real connections, `driving_test.exs` and
`owed_test.exs` say each rule once.

## Still plain functions

`Pay.checkout/2`, `checkout_order/3`, `cart_changed/3`, `order_changed/2`, `refresh/1`, `place_order/1`, `settle/3`,
`capture/1`, `refund/3`, `accept/2` and `give_back/2` are functions of a module. They are best as actions with code
interfaces of the domain. Their names and answers stay as they are for lanes 4.4 and 5.1. What it would take:

- those of one row (`refresh`, `place_order`, `capture`, `refund`, `give_back`, `accept`) as update actions of `Checkout`
  and `Payment` with `transaction? false` and a manual body in `pay/__actions/`, since they ask a provider in the middle;
- `checkout`, `checkout_order`, `cart_changed`, `order_changed` as generic actions of `Checkout`, also with no transaction;
- `settle/3` as an update of `Checkout` that joins the caller's transaction and returns its answer as a value: an
  `{:error, _}` of an action would undo the notice it just wrote;
- a policy for each: the system's own (`forbid_if always()`), but for `accept`, `give_back` and `refund`, which have a person.

`accept/2` and `give_back/2` already run the actions of the same names as the person who pressed, so no policy is missed.

## The pages: Payments, One provider, Tax

`/admin/dashboard/commerce/payments`, `/payments/:id` and `/tax`, with the right `payment`. A master on All stores picks a
store first. What the boards show and the pages do not have yet, each with its lane:

| On the board | Now |
|---|---|
| "Send a test event", a test payment | "Check the connection": it asks the provider about the keys and the address, and moves no money |
| "Ready for the bank", "To the bank", Payouts | lane 7.1 |
| The order of a payment | its number once 4.4 has orders |
| "Lines to watch", tax collected, "For the tax office" | they need orders and the tax report |
| Rates by place | no service gives them; "Try a cart" asks for one sum |
| Rolling a secret key | done at the provider; "Paste new keys" replaces it here |
| "Used by" | for a master, the stores that have a connection |
| "Export" | not there: the payments of a store have no list of their own yet, only what needs a person |
| The ways to pay as a table with a head | `StepCards`, as every order a person sets by hand |
| "Tax number" and "Stop" as buttons of a place | in the menu of its row: three buttons do not fit beside a long country |

## Broken on purpose

Each of these was taken out of a copy of the code, and the tests had to go red.

| Taken out | A direct test sees it | The random runs of `life_test.exs` see it |
|---|---|---|
| an ended attempt still counts, a second attempt does not end the first, a late one is not closed, another store's sale | yes | yes |
| the refund cap, asking the provider, the cap of what an order owes, the mark of an attempt given back | yes | no: a gap in `TODO.md` |
| the lock on a cart, the lock on refunds | yes, `at_once_test.exs` | it runs one step at a time |
| a cart paid twice, money nobody hears of, a stale move | yes | not run alone |

## The shapes

`Pay.GoingBack` and `Carts.Snapshot` are each one nested shape, made by `builder/1`. The keys are one too, `Pay.Keys`, and a plugin's
provider may bring its own (`Keys.struct_of/1`): that is why `test_keys` and `live_keys` stay maps on the row, checked by
the shape in `FittingKeys` and then sealed.
