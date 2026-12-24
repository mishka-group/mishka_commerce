# Places on pages

A part of yours on an admin page of Commerce: a card, a button, a column. A place with no part draws nothing, so a store
without your plugin sees no gap.

```elixir
defmodule MyShop.CareCard do
  @moduledoc "How to look after a product, beside it."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.product_side(),
    key: "my_shop.care_card",
    label: "Care",
    summary: "How to look after the product.",
    render: {__MODULE__, :card},
    permissions: ["admin:dashboard:commerce:catalogue"]

  alias MishkaCommerceWeb.Components

  @doc "The card, given `part`, `record` (the product) and `context`."
  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <Components.card title={gettext("Care")} testid="my-shop-care">
      {gettext("Wash by hand.")}
    </Components.card>
    """
  end
end
```

- **`render: {module, function}`** is a function component, **`component:`** a LiveComponent, for a part with a state of its
  own. Give one of them.
- It is given `part`, `record` and `context`. `context.site_id` is the store and `nil` for a master who looks at All
  stores; `context.actor` is the person. On All stores a part is drawn when it is on by default.
- **`permissions`**: holding any one is enough. Leave it out only for what every person on that page may read. It hides the
  part; the action behind it needs its own policy.
- `shown?/1`, when you define it, is given `context` and says whether to draw at all.
- `order` is its rank in the place, low first. `icon` and `tone` are for a button.
- Draw with `MishkaCommerceWeb.Components`. A table or a form in your part is mishka_gervaz's, with
  `ui_adapter MishkaCommerceWeb.UIAdapter`.
- Read your data in the part, for its one record. A column is drawn for each row: read nothing in it, use what the record
  holds.

## Drawn now

| Place | Status | Where | `record` | Note |
|---|---|---|---|---|
| `commerce:overview:cards` | now | a card of the Overview, which each person moves, widens or hides | none | with its label over it |
| `commerce:products:filters` | now | beside the filters of Products | none | it draws; the list is not narrowed by it |
| `commerce:products:grid_columns` | now | a column of the price grid | the variant | - |
| `commerce:products:columns` | now | a column of the list | the product | - |
| `commerce:product:actions` | now | the head of One product | the product | a button; with no look of its own its press runs `handle` |
| `commerce:product:main` | now | the wide column | the product | - |
| `commerce:product:timeline` | now | under "What happened" | the product | - |
| `commerce:product:side` | now | the narrow column | the product | - |
| `commerce:collection:side` | now | the narrow column of One collection | the collection | - |
| `commerce:product_edit:set` | now | in the card of a set, under its parts | the saved product, `nil` while it is new | - |
| `commerce:product_edit:sections` | now | the end of the wide column of the editor | the same | - |
| `commerce:product_edit:related` | now | under the products shown beside it | the same | - |
| `commerce:product_edit:sold_out` | now | under "When sold out" | the same | - |
| `commerce:stock:filters` | now | beside the filters of Stock | none | it draws; the list is not narrowed by it |
| `commerce:stock:locations` | now | under the places | none | - |
| `commerce:orders:filters` | now | beside the filters of Orders | none | it draws; the list is not narrowed by it |
| `commerce:orders:columns` | now | a column of the list | the order with its lines | - |
| `commerce:orders:bulk_actions` | now | the bar of the picked orders | none | its press runs `handle`, given `"ids"`: the picked orders its person may read, a hundred at most |
| `commerce:order:actions` | now | the head of One order | the order with its lines | a button; with no look of its own its press runs `handle` |
| `commerce:order:main` | now | the wide column | the same | - |
| `commerce:order:timeline` | now | under "What happened" | the same | - |
| `commerce:order:side` | now | the narrow column | the same | - |
| `commerce:order:risk` | now | under the risk of the payment | the same | what you know of the risk. It holds nothing by itself |
| `commerce:shipment:actions` | now | the head of One parcel | the `MishkaCommerce.Delivery.Shipment` | a button; with no look of its own its press runs `handle` |
| `commerce:shipment:side` | now | the narrow column of One parcel | the same | who only packs opens this page: show no price and nothing of the buyer |
| `commerce:returns:filters` | now | beside the filters of Returns | none | it draws; the list is not narrowed by it |
| `commerce:return:actions` | now | the head of One return | the `MishkaCommerce.Returns.Return` | a button; with no look of its own its press runs `handle` |
| `commerce:return:money` | now | the card with the money of One return | the same | say what it is, not what to press: money goes back by one button |
| `commerce:return:side` | now | the narrow column of One return | the same | a card |
| `commerce:customers:tiles` | now | the tiles over the list | none | - |
| `commerce:customers:groups` | now | the groups over the list | none | - |
| `commerce:customer:actions` | now | the head of One customer | the customer | a button; with no look of its own its press runs `handle` |
| `commerce:customer:tiles` | now | the tiles over one customer | the customer | - |
| `commerce:customer:main` | now | the wide column | the customer | - |
| `commerce:customer:credit` | now | under the store credit | the customer | - |
| `commerce:customer:timeline` | now | under what happened | the customer | - |
| `commerce:customer:side` | now | the narrow column | the customer | - |
| `commerce:discount:actions` | now | the head of One discount | the discount | a button; with no look of its own its press runs `handle` |
| `commerce:discount:side` | now | the narrow column | the discount | - |
| `commerce:provider:side` | now | the narrow column of One provider | a `MishkaCommerce.Pay.ProviderRow`: its `id` is the provider's | - |
| `commerce:tax:buyers` | now | under the business buyers of Tax | none | - |
| `commerce:settings:sections` | now | a card of Settings | none | say `area:`: `"main"`, `"side"` or `"setup"` |
| `commerce:mobile:product` | now | One product on a phone | the product | - |

## Not drawn yet

The page, or the spot on it, is not built. The names are fixed.

| Place | Status |
|---|---|
| `commerce:shipping:pickup` | now |
| `commerce:shipping:local` | now |
| `commerce:zone:side` | now |
| `commerce:carts:recovery` | not yet |
| `commerce:cart:actions` | not yet |
| `commerce:cart:side` | not yet |
| `commerce:emails:campaigns` | now |
| `commerce:stores:columns` | not yet |
| `commerce:store:cards` | not yet |
| `commerce:extend:cards` | now |
| `commerce:module:side` | now |
| `commerce:developers:tools` | now |
| `commerce:mobile:tabs` | not yet |
| `commerce:mobile:return` | not yet |
| `commerce:mobile:cart` | not yet |
| `commerce:mobile:customer` | not yet |
| `commerce:mobile:discount` | not yet |
| `commerce:mobile:couriers` | not yet |
| `commerce:mobile:providers` | not yet |
| `commerce:mobile:plugin` | not yet |
