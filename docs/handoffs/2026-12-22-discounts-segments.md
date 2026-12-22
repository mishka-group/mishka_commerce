# Discounts and segments (lane 4.2)

To work here, start with [the guide of the area](../agents/offers.md).

Discounts (#51), One discount (#52) and Segments (#50), for what is built.

## Done

- **Offers** in `lib/mishka_commerce/offers/`: `Discount`, `DiscountCode`, `DiscountUse`; the pure count
  `Offers.Apply.apply/2`; `Offers.price/3`, `take/3`, `give_back/2`; codes, guesses, history; the pages' numbers in `Offers.Figures`.
- **Segments** in `lib/mishka_commerce/buyers/`: `Segment`, `SegmentMember`, `Buyers.Segments`.
- **Contracts**: `MishkaCommerce.Plugin.DiscountKind`, `MishkaCommerce.Plugin.SegmentField`, each with its case.
- **Pages**: the list with its numbers, one discount with "Try it on a cart", many single codes and their file, segments.
- **Test verbs**: `MishkaCommerce.Test.Offers` (`discount`, `segment`, `price`, `buys`, `cancels`).

## What checkout and orders call

| When | Call | What it promises |
|---|---|---|
| the cart or a typed code changed | `Offers.price(cart, site_id, code: _, visitor: _, address: _, customer: _, orders_before: _, user: _)` | Always a price. A code that does not count is in `why_not`, in words for the buyer. Writes nothing; asks plugins, so call it with no transaction open |
| the next price of the same cart | the same with `code_id: applied.code_id` in place of `code` | No try is counted |
| the order is placed, in its transaction | `Offers.take(applied, %{id: order_id, customer: _, cart: _, orders_before: fn ids -> count end}, site_id)` | `{:ok, _}` once and for all, or `{:refuse, sentence}`. Never over a limit, never at a price nobody saw. Twice for one order is once |
| the order is cancelled, in its transaction | `Offers.give_back(order_id, site_id)` | The uses are free again, once |

**Lock order:** cart, payment attempts, payment, order, then ours: **customer, discounts by id, code**, then the
stock's hold and levels. The customer is held `FOR NO KEY UPDATE`, so a row that points at them does not wait.

Checkout must:

1. build the order's cart from its own rows, inside the transaction, and never from what the browser sent;
2. find the customer with `Buyers.enter/3`, and give `user` from the session alone;
3. keep `applied.code_id` on the cart's row, and no typed code;
4. on `{:refuse, sentence}` roll back, price again, show the new total and the sentence, and let the buyer press again.

## The border: whom each input is from, and where it is judged

| Input | From | Judged | What a changed one gets |
|---|---|---|---|
| the typed code | visitor | `price/3`: a try is counted before the lookup, and given back when right | a sentence that never says whether another code exists |
| the visitor key | visitor's cookie | `Guesses`: 10 wrong. A new cookie is a new visitor, so the network limit stands behind it | nothing |
| the email | visitor | `Buyers.enter/3` finds the customer; `take/3` judges the rules for the customer **of the order** | a discount for a segment or a first order is refused at the order |
| the lines, quantities, delivery | visitor picks, our rows price | `take/3` works the price out from the order's own rows | "the price changed" |
| `code_id` | our cart row | looked up in the store, and judged like a code | a stranger's id is no way round a rule |
| who is signed in (`user`) | session | an account counts only when `user.id == customer.user_id` | an email somebody typed proves nothing |
| the client address | the CMS, by `trusted_proxies` | `Guesses`: 100 wrong for a network | without one there is no network limit |
| how many orders before | our rows | `take/3` asks `orders_before` while the customer is held | of two first orders at once, one is the first |
| the rules, the days, the limits, the segment | our rows | `price/3`, and again in `take/3` with the rows held | refused with its reason |
| a plugin's answer | plugin | `price/3` only; it stands for that cart and that amount | with either changed it counts for nothing |

`test/mishka_commerce/offers/border_test.exs` follows this table: it changes each input between the price and the order.

Accepted: whoever types a buyer's email can use a discount that is meant for that buyer. It is judged by the order's
email, and the order and its emails go to that buyer.

## Guessing

Wrong tries in ten minutes: 10 of a visitor, 10 of an account, 100 of a network. A right code is given back its try. All
wrong tries of a store are counted and refuse nobody: at 200 the sellers read "Someone is trying many discount codes" (ADR 0027).

Every made code, a single one, one of 5,000, one left empty and the one of a copy, comes from `Codes.word/0`:
31^10 = 819,628,286,980,801, or 49.5 bits, from `:crypto.strong_rand_bytes/1`. With 5,000 in a store a try is right once in
1.6 × 10^11; a million tries a day find one after about 450 years. A plugin's kind has no code maker of its own: its
discounts get their codes the same way.

## Who needs what

- **Orders (4.4)**: the two calls above. The parts of the page that wait for them are in `TODO.md`; `DiscountUse` has the order's id.
- **Cart and checkout (5.1)**: `price/3` and `take/3`; `?code=` in the shop's address, which the link of "Hand it out" carries.
- **Conditions on orders**: add a field to `Buyers.SegmentFields` beside `tag`, `mail` and `guest`, once `Customer` has the aggregate. The
  form, the ideas and the card "What a segment can look at" draw it by themselves.
- **Privacy (6.3)**: a use has the customer's id and no name. A `SegmentMember` row goes when the customer's row is deleted; an erase that keeps
  the row must delete theirs, or wait for the job, which takes out who fits no more.
- **Campaigns**: `/commerce/segments/:id/buyers` is only who agreed to email.

## Decided

- ADR 0026 to 0029.
- What stacks: the set that saves the buyer most among those that allow each other, the automatic ones counted first.
- `buy_x_get_y` is one of our own kinds, which the board does not show. `product_ids` and `collection_ids` work and are not drawn.
- To a buyer an unknown, draft, paused, scheduled and ended code read the same. The staff reads the true reason.
- A copy is a draft with a fresh code, no uses and no single codes. A draft's code can be changed; one that ran keeps it.
- A deleted discount frees its codes. Undo takes them back, unless another discount has them by then.
- Making many codes has no Undo; "Delete them" is beside it. A used one stays for its order.
- The currency of a discount is the store's when it was made.
- The seller's own "Try it on a cart" counts no guess.

## Against the design

- Nothing is drawn for what waits: orders that used it, spent, the split of buyers, "Email them", "Ask Automation",
  Import / Export, the share of all orders.
- Single codes are a prefix and ten characters, where the board has six.
- The state "used up" stands under the tab "Ended".
- The copy button of a row has a word beside its icon.
- The table of a segment's buyers has where they live in place of orders, spent and group.
- A segment belongs to one store. A master on All stores sees each store's.

## How it was seen

Drawn by a LiveView test, saved as HTML and opened beside the boards, light and dark, 1440 and 390 px, right to left too, as a
store's admin, a seller without the customers' right and a master on All stores, in dollars and in yen, with a plugin's part in each
place. The lab host was not restarted, so a walk in a running CMS is still to do.
