# Test a plugin

Commerce ships its test kit in `lib/`: your suite uses it as ours does.

## Start

One call in `test/test_helper.exs`, before `ExUnit.start/1`: `MishkaCommerce.Test.setup!/1`, with `otp_app:`, your test `repo:`
and `endpoint:`, and in `sweep:` the first part of your test plugins' names. Its doc has each option.

## The contract, then your own test

```elixir
defmodule MyShop.TypeFirstTest do
  use MishkaCommerce.Test.PluginCase,
    plugin: MyShop.TypeFirst,
    payload: %{product: %{type: nil}},
    async: true

  import MishkaCommerce.Test.{Assertions, Catalogue, World}

  test "a product with no type stays a draft" do
    world()
    |> store(:kiln)
    |> person(:owner)
    |> plug_in(MyShop.TypeFirst)
    |> draft(:mug)
    |> assert_unchanged(&act(&1, "publishes the mug", fn world -> publish(world) end))
    |> assert_refused("Say what type it is.")
  end

  defp publish(world), do: MishkaCommerce.publish_product(thing(world, :mug), as(world))
end
```

The first lines prove the contract: it says what it is in words, defines every callback, joins its event, and is switched for
one store alone. `payload:` is a question's; a map, or `{module, function}` given the store. The test below proves what your
plugin is for.

| Your plugin | Its case |
|---|---|
| a question, a notice, a part of a page | `MishkaCommerce.Test.PluginCase` |
| a kind of product | `MishkaCommerce.Test.ProductKindCase` |
| a source of rates | `MishkaCommerce.Test.MarketCase` |
| the colours of the tiles | `MishkaCommerce.Test.PaletteCase` |
| texts to translate | `MishkaCommerce.Test.TextsCase` |
| something that waits for a person | `MishkaCommerce.Test.NeedCase` |
| a reason for a return, a way something comes back | `MishkaCommerce.Test.ReturnKindCase` |
| a kind of discount | `MishkaCommerce.Test.DiscountKindCase` |
| a field of a segment | `MishkaCommerce.Test.SegmentFieldCase` |
| a rule of a collection | `MishkaCommerce.Test.CollectionRuleCase` |
| a way to pay | `MishkaCommerce.Test.PayWayCase` |
| a tax service | `MishkaCommerce.Test.TaxServiceCase` |
| a price for the delivery | `MishkaCommerce.Test.RateCase` |
| a courier | `MishkaCommerce.Test.CarrierCase` |
| what measures a distance | `MishkaCommerce.Test.PluginCase`, with `MishkaCommerce.Test.Delivery` |
| a step of an order | `MishkaCommerce.Test.FlowStepCase` |
| a page of rules | `MishkaCommerce.Test.PolicyPageCase` |
| a search | `MishkaCommerce.Test.SearchSourceCase` |
| a product feed | `MishkaCommerce.Test.FeedCase` |
| a format of files | `MishkaCommerce.Test.IoFormatCase` |
| a source of rows | `MishkaCommerce.Test.IoSourceCase` |
| a tag of another company | `MishkaCommerce.Test.TagCase` |
| a block for the page builder | `MishkaCommerce.Test.BlockCase` |
| a paper of an order | `MishkaCommerce.Test.OrderDocumentCase` |

## A test is one pipe

`world/0` starts it, each step takes the world and answers it, and a failed assertion prints the story so far.

```elixir
defmodule MyShop.TellTheCatalogueTest do
  use MishkaCommerce.Test.PluginCase, plugin: MyShop.TellTheCatalogue, async: true

  import MishkaCommerce.Test.{Assertions, Catalogue, World}

  test "a product that goes live queues one job" do
    world()
    |> store(:kiln)
    |> person(:owner)
    |> plug_in(MyShop.TellTheCatalogue)
    |> draft(:mug)
    |> act("publishes the mug", &MishkaCommerce.publish_product(thing(&1, :mug), as(&1)))
    |> assert_told(MishkaCommerce.Events.product_published())
    |> then(&assert_job(&1, MyShop.CatalogueJob, %{"product_id" => thing(&1, :mug).id}))
  end
end
```

- **Stores and people**: `store/2`, `person/2`; `as/1` is the tenant and the actor of a call. `MishkaCommerce.Test.World`.
- **Rows**: `MishkaCommerce.Test.Catalogue`, `Buyers` and `Stock` make products, customers and units by their real actions.
- **What happened**: `assert_ok/1`, `assert_refused/2`, `assert_told/3`, `assert_unchanged/2`, `assert_job/3`.
  `MishkaCommerce.Test.Assertions`.
- **Somebody else's plugin**: `answer/3` answers a question for one store, `hear/2` listens.

A part of a page is drawn with `MishkaCommerceWeb.Slots.place/1`:

```elixir
defmodule MyShop.CareCardTest do
  use MishkaCommerce.Test.PluginCase, plugin: MyShop.CareCard, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  test "it stands beside a product", %{store: store} do
    clerk = MishkaCommerce.Test.actor(store, ["admin:dashboard:commerce:catalogue"])

    drawn =
      render_component(&MishkaCommerceWeb.Slots.place/1,
        name: MishkaCommerce.Events.product_side(),
        user: clerk,
        about: %{}
      )

    assert drawn =~ "my-shop-care"
  end
end
```

- Keep `async: true`: `plug_in/2` turns the plugin on for one store alone. `MishkaCommerce.Test.plug_in/1` is for a plain hook,
  changes it for all, and is not for an async test.
- No sleep: the assertions wait for the processes of the notices to end.
- A payment is answered by `MishkaCommerce.Test.stub_pay/4`; nothing calls a provider.
