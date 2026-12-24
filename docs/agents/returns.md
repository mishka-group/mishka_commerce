# Returns: a guide of the area

Read this before you change `lib/mishka_commerce/returns/`, its pages, or call it. Why it is so: [ADR 0120](../adr/0120-a-return-is-settled-in-three-presses.md) (its way),
[ADR 0121](../adr/0121-money-kept-for-store-credit-is-noted-on-its-payment.md) (store credit in place of money).

## Where things are

| What | Where |
|---|---|
| what a buyer's page and plugins call | `returns/returns.ex` |
| one return, its state and who may do what | `return.ex`, its actions in `__fragments/return_moves.ex` |
| asking, by a buyer inside the rules or by a person | `__changes/asked.ex` |
| yes, no, it came back, and their Undo, with the shelf and the emails | `__changes/moves.ex` |
| which pieces the buyer has, how many are free to send back, what they are worth | `delivered.ex` |
| the rules, as settings `commerce.returns.*` | `rules.ex`; what the way back costs `postage.ex` |
| the reasons and the ways, both plugins | `reasons.ex`, `ways.ex`, `plugin/return_reason.ex`, `plugin/return_way.ex` |
| what a store changed about a reason, and its own ones | `reason_row.ex` |
| the money: decided, sent, noted | `settling.ex`, `plan.ex` |
| another one | `another.ex`, which makes its order with `delivery/resend.ex` |
| what the buyer is offered on the page of their order, and told of it | `offer.ex`, drawn by the block `commerce-order-return`, pressed at `MailController.asks_back/2` |
| the pages Returns, One return and the card on One order | `parts/returns/` and `live/admin/dashboard/{returns,return}/` |
| the credit notes, for every refund of the store | `credit_note.ex`, written by `noting.ex` |
| what plugins, webhooks and rules are told | `return_facts.ex` |
| test verbs | `MishkaCommerce.Test.Returns`; for a plugin `MishkaCommerce.Test.ReturnKindCase` |

## The calls, and what they promise

| Call | Promise |
|---|---|
| `Returns.ask(order, facts)` | the buyer asks, inside the rules. Whoever calls has proved whose order it is |
| `MishkaCommerce.ask_return(order_id, pieces, facts, opts)` | a person writes it down, also after the days |
| `approve_return`, `decline_return`, `receive_return` | each once; `take_back_return_approval` and `return_not_received` undo two of them |
| `choose_return(return, facts, opts)` | another way, another wish, another postage, while it is not settled |
| `settle_return(id, opts)` | money, credit or another one, once, however often it is pressed. It needs the permission to refund and asks providers: no transaction may be open |
| `take_back_another(id, opts)` | cancels the order that sends another one, while it did not leave |
| `Settling.would(return, order)` | what a press would give now, for the page to say before it |

## What must stay true

- The order is locked before the return, the return before the payments. Whoever changes a return reads it again under that lock.
- Nothing goes back that is not left: `Pay.Figures.left/1` for money, the credit lines of the order for store credit.
- The plan on the return is written before a provider is asked and never changed after. A refund has its reference from the return, its moment and the payment.
- What was faulty is never put on the shelf.
- `words` is what a buyer wrote. No plugin, webhook or log has it.
