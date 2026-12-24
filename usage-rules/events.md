# Questions and notices

What Commerce asks before it does something and tells after it did, with the payload of each. A test holds this page
against the code (`test/mishka_commerce/agent_files_test.exs`): a name that is missing, or one marked wrong, fails it.

Every payload is a map with atom keys. `site_id` is in all of them and is not repeated below. A record in it is the
struct as it was read then: load nothing from it that you do not need, and never keep it.

## Answer a question

The module is the example of [../usage-rules.md](../usage-rules.md). `ask/2` answers one of two:

- `{:ok, payload}`: go on. Of what you give back **only the keys under "May change" are read**; the rest stays as Commerce
  had it, left out or changed. The next plugin is given your change.
- `{:refuse, sentence}`: stop. No later plugin is asked. The sentence, translated by you, is what the person reads.

A refusal reaches the caller as an `Ash.Error.Changes.InvalidChanges` on the field in the table, with your sentence, before
the transaction opens: nothing was written. You run in a process of your own with your own connection to the database.

A module that is a plain mishka_installer hook on the event runs too, for every store, with no switch. It refuses by putting
`:refuse` with the sentence in the payload. Prefer the contract.

### Asked now

| Question | Status | Payload | May change | A refusal |
|---|---|---|---|---|
| `commerce:product:before_publish` | now | `product`: the `MishkaCommerce.Catalogue.Product`, still as it was | nothing | the save is refused with the sentence on `status`; the product stays as it was |
| `commerce:product:before_delete` | now | `product` | nothing | the same, on `status` |
| `commerce:collection:before_delete` | now | `collection`: the `MishkaCommerce.Catalogue.Collection` | nothing | refused; the collection stays, and the person reads the sentence |
| `commerce:product:before_show` | now | `product`; `actor`: who looks, or `nil` | nothing | the product is not shown: its page answers "not found", and no list, search, feed or sitemap has it |
| `commerce:search:before_query` | now | `query`: what the visitor typed; `language` | `query` | nothing is found, and the visitor reads the sentence |
| `commerce:stock:before_move` | now | `move`: a map, below | nothing | the change is refused with the sentence on `units`, whole |
| `commerce:store:before_create` | now | `store`: a map of `site_id` and `order_prefix`, as there is no profile yet | nothing | the site is made no store, and the installer shows the sentence |
| `commerce:store:before_pause` | now | `store`: the `MishkaCommerce.Store.StoreProfile` | nothing | refused on `state`; the store stays open |
| `commerce:fields:before_save` | now | `field`: the `MishkaCommerce.Custom.Field` as it would be. Its `key` is nil when the store makes one from the name | nothing | refused on `name`; the field stays as it was, or is not made |
| `commerce:customer:before_merge` | now | `customer`: who stays; `other`: who is merged into them | nothing | refused on `id`; both stay |
| `commerce:discount:before_apply` | now | `discount`: its `id`, `name` and `kind`; `cart`; `amount`: what it takes off, as `Money` | `amount` | this discount takes nothing off, and the buyer reads the sentence |
| `commerce:tax:before_calculate` | now | `lines`: each with `reference`, `amount` and `quantity`; `address`; `currency` | `lines` | the tax is not worked out, so the checkout stops with the sentence |
| `commerce:cart:before_add` | now | `product_id`, `variant_id`, `quantity`; `unit_price`: the price of one, as `Money`; `user_id`: who is signed in, or nil | `unit_price` | the line cannot be bought, and the buyer reads the sentence at it. Asked as it goes in and each time the cart is priced, so answer the same each time, and quickly |
| `commerce:checkout:before_start` | now | `lines`: each with `product_id`, `variant_id`, `quantity` and `unit`; `total`; `currency`; `way` and `delivery`: their keys, or nil; `country`; `user_id` | nothing | nothing is held and nothing is paid. The buyer reads the sentence above the button |
| `commerce:order:before_place` | now | `order`: the facts of the order, with no number yet | nothing | no order is made. A payment that is there waits for a person of the store, who reads the sentence |
| `commerce:order:before_step` | now | `order`; `step`: the key of the step it is about to reach | nothing | refused on `step_key`; the order stays where it is. Not asked when the money brings it to Paid |
| `commerce:order:before_change` | now | `order`; `change`: `:hold`, `:release`, `:go_on_unpaid` or `:cancel` | nothing | refused on `state`; the order stays as it is |
| `commerce:email:before_send` | now | `email`: its key; `language`; `order`, or nil; `subject`; `body`: the text without the greeting and the items | `subject`, `body` | the email is not sent, and the seller reads the sentence in "What was sent". Asked in the job of the email, again at each try |
| `commerce:order:before_refund` | now | `order`; `amount`: how much is about to go back | nothing | no money goes back, and the person reads the sentence |
| `commerce:shipment:before_label` | now | `shipment`: a `MishkaCommerce.Delivery.ParcelFacts`; `carrier`; `service` | nothing | no label is bought, and the person reads the sentence |
| `commerce:extend:before_switch_off` | now | `plugin`: the key of the plugin a person is about to turn off in this store | nothing | it stays on, and the person reads the sentence. When the plugin itself fails here, it is turned off all the same |
| `commerce:refund:before_send` | now | `order`; `amount`; `return_id`: the return it is for, or `nil` | nothing | no money goes back and no store credit is given, and the person reads the sentence |
| `commerce:return:before_accept` | now | `return`: a `MishkaCommerce.Returns.ReturnFacts` | nothing | the return stays as it was asked, and the person reads the sentence on `state` |

`order` is a `MishkaCommerce.Orders.Facts`: its ids, amounts, states and lines, the country it goes to and the key of the way it is sent. It
never has a name, an email, an address or what a buyer wrote. Who may see those reads the order as a person who may.

### If your plugin sells or takes money itself

- A snapshot (`MishkaCommerce.Carts.Snapshot`) names a customer by `customer_id` only when you know who it is: the account that is
  signed in, or the one a person of the store picked. Never look one up by a typed email. Store credit and a discount for one segment are
  refused without it.
- What you take off comes with the `discounts` that take it off (`MishkaCommerce.Offers.price/3`), and a line that has to be sent comes with a
  delivery. A line with nothing to send says `delivered: false`. The currency is the store's. Anything else builds no snapshot or no order.
- An order that was cancelled takes no money. What arrives late waits for a person of the store, who gives it back.
- A test order is paid with test keys and a real order with live ones. Say `test: order.test` to `MishkaCommerce.Pay.checkout_order/3`.
  Money of the other kind pays nothing: it waits for a person of the store.

`move` is a map with `variant_ids`, `kind` and `actor_id`, and what the change is about:

| The person | More keys |
|---|---|
| receives a batch | `kind: :received`, `batch_id`, `units` in all |
| counts the shelf | `kind: :counted`, `way: :set`, `note`, and `location_id` when they counted one place. Asked once for all the variants, with no `units` |
| changes one variant by hand | any of `way`, `units`, `kind`, `note`, `location_id` |
| moves units to another place | `kind: :moved`, `units`, `from_id`, `to_id`, `note` |

What an order takes, ships or gives back is not asked here.

### Not asked yet

| Question | Status | Comes with lane | Will let you change |
|---|---|---|---|
| `commerce:io:before_import` | now | 8.1 import and export | `rows` |
| `commerce:io:before_export` | now | 8.1 import and export | `rows` |
| `commerce:store:before_close` | not yet | 7.4 stores | nothing |
| `commerce:plan:before_change` | not yet | 7.4 plan | nothing |

## Hear a notice

```elixir
defmodule MyShop.TellTheCatalogue do
  @moduledoc "Sends each product that goes live to the shop's printed catalogue."

  use MishkaCommerce.Plugin.Notice,
    on: MishkaCommerce.Events.product_published(),
    key: "my_shop.tell_the_catalogue",
    label: "Printed catalogue",
    summary: "Adds a product to the printed catalogue once it is live."

  @impl true
  def heard(%{product: %{id: id}}, site_id) do
    %{"product_id" => id, "site_id" => site_id}
    |> MyShop.CatalogueJob.new()
    |> Oban.insert()
  end
end
```

```elixir
defmodule MyShop.CatalogueJob do
  @moduledoc "Sends one product. It reads the product again, in its own store."

  use Oban.Worker, queue: :commerce_hooks, unique: [period: 60]

  @impl true
  def perform(%{args: %{"product_id" => id, "site_id" => site_id}}) do
    with {:ok, _product} <- MishkaCommerce.public_product(id, tenant: site_id), do: :ok
  end
end
```

What `heard/2` answers is not read, and a failure is logged and never undoes what happened. The queue `commerce_hooks` is
Commerce's own for this.

### Told now

A notice that comes of what a rule of the store did (`MishkaCommerce.Custom.Rule`) also has `by_rule`, the id of that run. If you answer a
notice by changing the same record, leave those alone, or you and the rule call each other.

| Notice | Status | Payload | When |
|---|---|---|---|
| `commerce:product:created` | now | `product` | a product was made |
| `commerce:product:updated` | now | `product` | anything else of it changed: a save, a price, a word, hidden, archived, brought back, or a set that followed the price of a part |
| `commerce:product:published` | now | `product` | it went live |
| `commerce:product:deleted` | now | `product`, as it was | it is gone |
| `commerce:stock:moved` | now | `move`: the `MishkaCommerce.Stock.StockMove` | one line of the stock log, so a batch of five variants tells five |
| `commerce:stock:ran_low` | now | `variant_id`, `product_id`, `state` (`:low` or `:sold_out`) | a variant of a live product was in stock and is no more. From low to sold out nothing is told again |
| `commerce:stock:came_back` | now | the same, `state` `:in_stock` or `:low` | it was sold out and is no more |
| `commerce:stock:back_for_buyer` | now | `request_id`, `variant_id` | a buyer who asked is to be written to |
| `commerce:stock:confirm_buyer` | now | `request_id`, `variant_id` | an address that was typed is to be asked if it is its owner's wish |
| `commerce:order:placed` | now | `order`: the facts of the order | an order was made, paid or not. Once, however often the payment is told |
| `commerce:order:paid` | now | `order` | its money is all there |
| `commerce:checkout:paid` | now | `order` | the money of an order that came from a cart is all there, right after `commerce:order:paid`. Not told of an order a person of the store made |
| `commerce:cart:left` | now | `cart`: its `id`, `stage`, `units`, `goods_worth`, `language`, `left_at`, `won_at` and `won_order_id`, and nothing of its buyer | nobody pressed in it for as long as the store says. Again when its buyer came back and went away once more |
| `commerce:cart:recovered` | now | `cart` | a left cart that got a reminder, or whose link was opened, is an order |
| `commerce:order:step_done` | now | `order`; `step`: the one it reached; `from`: the one before; `reached`: which of `:paid`, `:packed`, `:shipped` and `:delivered` it came past, whatever the store put between them | it moved on |
| `commerce:order:changed` | now | `order` | it was held, let go, cancelled, or went a step back |
| `commerce:order:refunded` | now | `order` | more of its money went back, `refunded` in all |
| `commerce:shipment:moved` | now | `shipment`: the `MishkaCommerce.Delivery.ParcelFacts`; `from`: the state before, nil for a new one | it was packed, handed over, out for delivery, delivered, lost, came back, or was opened again. Once for each, however often a courier says it |
| `commerce:shipment:changed` | now | `shipment` | it has another courier or another number |
| `commerce:shipment:quiet` | now | `shipment` | nothing was heard of it for the days the store set. Once, until something is heard of it |
| `commerce:store:created` | now | `store` | a site was made a store |
| `commerce:store:paused` | now | `store` | the store stopped selling |
| `commerce:store:opened` | now | `store` | it sells |
| `commerce:collection:created` | now | `collection`: the `MishkaCommerce.Catalogue.Collection` | a collection was made |
| `commerce:collection:updated` | now | `collection` | its words, rules, order, products or place in the menu changed, or it was brought back. A product that begins or ends to fit a rule is not told |
| `commerce:collection:deleted` | now | `collection`, as it was | it is gone from the site. It can still be brought back |
| `commerce:segment:joined` | now | `segment`: its `id` and `name`; `customer_id` | a buyer fits a segment that did not hold them, seen when the segment is refreshed |
| `commerce:segment:left` | now | the same | a buyer of the segment does not fit any more |
| `commerce:payment:accepted` | now | `payment`: the `MishkaCommerce.Pay.Payment` | a person of the store had the order placed for money that came after its attempt had ended or was replaced |
| `commerce:refund:sent` | now | `order`; `amount`; `return_id` when it was for a return | a person gave money or store credit back, once for each time |
| `commerce:return:asked` | now | `return`: a `MishkaCommerce.Returns.ReturnFacts` | a buyer, or a person of the store for them, asked to send something back |
| `commerce:return:received` | now | `return` | a person said that it came back |

A `shipment` never has a name, an address or the number to follow it with: such a number opens a page of the courier with the address on it.

`back_for_buyer` and `confirm_buyer` carry no address, by design. Who sends that mail reads it as the mail leaves, with
`MishkaCommerce.Stock.letter/2`, which answers `:silent` when the owner of the address has stopped meanwhile.

### Not told yet

| Notice | Status | Comes with lane |
|---|---|---|
| `commerce:payout:paid` | not yet | 7.1 payouts |
| `commerce:payout:failed` | not yet | 7.1 payouts |
| `commerce:customer:erased` | not yet | 6.4 privacy |
| `commerce:store:closed` | not yet | 7.4 stores |
| `commerce:plan:changed` | not yet | 7.4 plan |

The lanes are in `docs/plan/build-order.md` of the repository.

## Watch your plugin

`[:mishka_cms, :commerce_plugin, :run, :stop]` is a span for each run, with `plugin`, `event`, `site_id` and `outcome`.
`MishkaCommerce.PluginRun` lists the three events and their metadata.
