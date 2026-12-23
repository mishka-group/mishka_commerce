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
| `commerce:stock:before_move` | now | `move`: a map, below | nothing | the change is refused with the sentence on `units`, whole |
| `commerce:store:before_create` | now | `store`: a map of `site_id` and `order_prefix`, as there is no profile yet | nothing | the site is made no store, and the installer shows the sentence |
| `commerce:store:before_pause` | now | `store`: the `MishkaCommerce.Store.StoreProfile` | nothing | refused on `state`; the store stays open |
| `commerce:customer:before_merge` | now | `customer`: who stays; `other`: who is merged into them | nothing | refused on `id`; both stay |
| `commerce:discount:before_apply` | now | `discount`: its `id`, `name` and `kind`; `cart`; `amount_minor`: what it takes off | `amount_minor` | this discount takes nothing off, and the buyer reads the sentence |
| `commerce:tax:before_calculate` | now | `lines`: each with `reference`, `amount` and `quantity`; `address`; `currency` | `lines` | the tax is not worked out, so the checkout stops with the sentence |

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
| `commerce:product:before_show` | not yet | 4.3 storefront | nothing |
| `commerce:cart:before_add` | not yet | 5.1 cart and checkout | `unit_price_minor` |
| `commerce:checkout:before_start` | not yet | 5.1 cart and checkout | nothing |
| `commerce:order:before_place` | not yet | 5.1 cart and checkout | nothing |
| `commerce:order:before_step` | not yet | 4.4 order flow | nothing |
| `commerce:order:before_change` | not yet | 5.2 orders | nothing |
| `commerce:order:before_refund` | not yet | 6.2 refunds | nothing |
| `commerce:refund:before_send` | not yet | 6.2 refunds | nothing |
| `commerce:return:before_accept` | not yet | 6.2 returns | nothing |
| `commerce:shipment:before_label` | not yet | 6.1 shipments | nothing |
| `commerce:search:before_query` | not yet | 4.3 storefront | `query` |
| `commerce:email:before_send` | not yet | 5.3 emails | `subject`, `body` |
| `commerce:fields:before_save` | not yet | 7.2 custom fields | nothing |
| `commerce:io:before_import` | not yet | 8.1 import and export | `rows` |
| `commerce:io:before_export` | not yet | 8.1 import and export | `rows` |
| `commerce:extend:before_switch_off` | not yet | 7.3 extend | nothing |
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
| `commerce:store:created` | now | `store` | a site was made a store |
| `commerce:store:paused` | now | `store` | the store stopped selling |
| `commerce:store:opened` | now | `store` | it sells |
| `commerce:collection:created` | now | `collection`: the `MishkaCommerce.Catalogue.Collection` | a collection was made |
| `commerce:collection:updated` | now | `collection` | its words, rules, order, products or place in the menu changed, or it was brought back. A product that begins or ends to fit a rule is not told |
| `commerce:collection:deleted` | now | `collection`, as it was | it is gone from the site. It can still be brought back |
| `commerce:segment:joined` | now | `segment`: its `id` and `name`; `customer_id` | a buyer fits a segment that did not hold them, seen when the segment is refreshed |
| `commerce:segment:left` | now | the same | a buyer of the segment does not fit any more |
| `commerce:payment:accepted` | now | `payment`: the `MishkaCommerce.Pay.Payment` | a person of the store had the order placed for money that came after its attempt had ended or was replaced |

`back_for_buyer` and `confirm_buyer` carry no address, by design. Who sends that mail reads it as the mail leaves, with
`MishkaCommerce.Stock.letter/2`, which answers `:silent` when the owner of the address has stopped meanwhile.

### Not told yet

| Notice | Status | Comes with lane |
|---|---|---|
| `commerce:cart:left` | not yet | 6.3 abandoned carts |
| `commerce:checkout:paid` | not yet | 5.1 cart and checkout |
| `commerce:order:placed` | not yet | 5.1 cart and checkout |
| `commerce:order:paid` | not yet | 5.1 cart and checkout |
| `commerce:order:changed` | not yet | 5.2 orders |
| `commerce:order:step_done` | not yet | 4.4 order flow |
| `commerce:order:refunded` | not yet | 6.2 refunds |
| `commerce:refund:sent` | not yet | 6.2 refunds |
| `commerce:payout:paid` | not yet | 7.1 payouts |
| `commerce:payout:failed` | not yet | 7.1 payouts |
| `commerce:return:asked` | not yet | 6.2 returns |
| `commerce:return:received` | not yet | 6.2 returns |
| `commerce:shipment:moved` | not yet | 6.1 shipments |
| `commerce:customer:erased` | not yet | 6.4 privacy |
| `commerce:store:closed` | not yet | 7.4 stores |
| `commerce:plan:changed` | not yet | 7.4 plan |

The lanes are in `docs/plan/build-order.md` of the repository.

## Watch your plugin

`[:mishka_cms, :commerce_plugin, :run, :stop]` is a span for each run, with `plugin`, `event`, `site_id` and `outcome`.
`MishkaCommerce.PluginRun` lists the three events and their metadata.
