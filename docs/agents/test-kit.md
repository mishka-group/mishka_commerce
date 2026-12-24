# The test kit

What `lib/mishka_commerce/test/` and `test/support/` give a test of Commerce, and what each area added. The kit in
`lib/` is shipped: a plugin's own suite uses it too (`usage-rules/testing.md`). Why it has this shape, and the rules:
[testing.md](testing.md). Current.

## Write a test as one pipe

```elixir
defmodule MishkaCommerce.Orders.PlaceTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCommerce.Events

  test "a plugin of the store stops an order, and nothing is written" do
    world()
    |> store(:kiln)
    |> answer(Events.order_before_place(), fn _payload -> {:refuse, "We rest today."} end)
    |> assert_unchanged(&act(&1, "places the order", fn world -> place(world) end))
    |> assert_refused("rest today")
    |> refute_told(Events.order_placed())
  end
end
```

(`place/1` is the order lane's own verb.)

| Part | Calls |
|---|---|
| Stores | `store(world, :kiln)`, `:matcha`, `:dar`: the design's three, with their currency, languages and details, and no rows. `store(world, :tea, currency: "JPY", languages: ["ja"])`: any other. A name used again goes back to that store |
| People | `person(world, :owner)`, `:master`, `:nobody`, `:visitor`, a ready set (`:packer`), or `person(world, :clerk, [names])` |
| Things | `thing(world, :mug, &create!(&1, Product, %{...}))`, read with `thing(world, :mug)`, read again with `refresh/2` |
| A step | `act(world, "says it in words", fun, keep: :order)`. `as(world)` is the tenant and the actor of a call |
| Plugins | `plug_in(world, MyPlugin)`, `answer(world, question, fun)`, `hear(world, notice)`, `switch/3`, `setting/3`: each for the current store alone |
| The answer | `assert_ok/1`, `assert_refused/2`, `assert_forbidden/1` |
| The news of the last step | `assert_told/3`, `refute_told/2`, `assert_announced/3` |
| The rows | `assert_unchanged/2`, `assert_changes(world, %{Order => %{made: 1}}, step)` over every resource of the domain |
| Jobs and cost | `assert_job/3`, `assert_queries/3` |

A failed assertion prints `story(world)`: each step in words, what it answered, what was told.

A notice is told in a process of its own. The assertions wait for those processes to end, so no test
waits by the clock and `refute_told/2` is not a guess.

**An area adds its verbs** as a module of plain functions that take a world and answer one, in
`lib/mishka_commerce/test/<area>.ex` (`MishkaCommerce.Test.<Area>`), and its tests import it. An
assertion of its own (a stock count, an order's total, a mail) is a function of the same shape there.
No shared file changes.

## Prove a plugin in three lines

```elixir
defmodule MyShop.NoPoBoxesTest do
  use MishkaCommerce.Test.PluginCase, plugin: MyShop.NoPoBoxes, async: true
end
```

A lane that makes a plugin kind writes its case too: a list of checks, as the moduledoc of
`MishkaCommerce.Test.PluginCase` shows (`MishkaCommerce.Test.PluginCaseTest.RateCase` is one).

What a plugin adds to the shop has a case each: `PolicyPageCase`, `SearchSourceCase`, `FeedCase`, `TagCase` and `BlockCase`, all in
`MishkaCommerce.Test`. `MishkaCommerce.Test.Storefront` looks at the shop as a visitor: `sees(world, "q=mug&sort=price")` answers the
names of what is found, `shop_pages/1` gives the store its pages.

A product kind is proved with `use MishkaCommerce.Test.ProductKindCase, plugin: MyShop.Voucher`.

A line of "Needs you" is proved with `MishkaCommerce.Test.NeedCase`. A reason and a way of a return with `MishkaCommerce.Test.ReturnKindCase`. A source of texts is proved with `MishkaCommerce.Test.TextsCase`, a source of rates with
`MishkaCommerce.Test.MarketCase`, a palette with `MishkaCommerce.Test.PaletteCase`. `MishkaCommerce.DataCase.rules!/0` defines a few switches for the card "Rules of the
store". A name in a sentence stands between marks of direction: compare it with `ConnCase.unmarked/1`.

## Products in a test

`import MishkaCommerce.Test.Catalogue`: `draft/3` and `live/3` make a product through its real action,
`variant/3` finds one of its variants, `save/3` saves it as the person who is there.
`words/2` are its texts and `picture/1` a picture of the store.

## Stock in a test

`import MishkaCommerce.Test.Stock`: `stocked/4` puts units on the shelf, `hold/4`, `take/3` and `ship/4` are a checkout,
its order and a parcel, `wait_out/1` lets the time of every checkout be over, `run_jobs/1` is the clock.
`assert_stock/3` compares a variant's numbers, and `assert_adds_up/1` proves that every number of the store is what its
moves and holds come to: end a test of a new way to change stock with it.

## A page in a test

A press or a filter answers before the table's own load does. `MishkaCommerce.ConnCase.at_rest/1` waits until the page has no
message and no async left, however many it takes from a form to the page and on to a table, and answers the HTML. Never count
renders, and write no `settled/1` of your own.

It waits for every page the test opened, as they share one database connection: LiveView stops the read of a table that leaves
a page, and one stopped inside a query ends that connection (`DBConnection.OwnershipError`). So a page that hears news finds
what it still draws first, and asks only those tables to read again (`segments/index.ex`, `all_again/1`).

## Buyers in a test, and two at once

`import MishkaCommerce.Test.Buyers`: `customer/3` (with `address:`, `note:`, `credit:`), `credit/3`, `agrees/3`,
`account/3` for a person who signs in on the shop, and `signs_in/2`. A rule that rests on a lock or a unique index
is proved with `MishkaCommerce.Test.AtOnce`: `committed/1` runs on real connections and deletes what it made,
`run/2` does one thing several times at the same moment. Take the lock out once and see the test fail.

## Discounts in a test

`import MishkaCommerce.Test.Offers`: `discount/3`, `segment/3`, `price/3`, `buys/4` and `cancels/2`. An amount is said as text in the store's
money: `discount(world, :five, kind: "amount", amount: "5.00")`, `price(world, code, cart: [costs: "48", delivery: "7"])`. A plugin's kind is proved with
`MishkaCommerce.Test.DiscountKindCase`, a plugin's condition with `MishkaCommerce.Test.SegmentFieldCase`, a
plugin's rule of a collection with `MishkaCommerce.Test.CollectionRuleCase`.

## Money in a test

A price of the kit is text in the store's money, `live(world, :mug, price: "28.00")`, and `money_of(world, "28.00")` is that amount.
A whole number in the verbs of the catalogue and of the provider is the smallest unit. An order is made with
text (`sold(world, :mug, costs: "12.50")`) and read as text by `plain/1`: `assert %{paid: "12.50"} = plain(order)`.

`import MishkaCommerce.Test.Pay`: `connected/3` for a store with a provider and keys of its own, `bank/2` for what the provider
answers, `message/4` and `worked/1` for what it sends, `assert_paid/3`. Nothing leaves the machine. A plugin's way to pay is proved with `MishkaCommerce.Test.PayWayCase`, a tax service with `MishkaCommerce.Test.TaxServiceCase`.

`import MishkaCommerce.Test.Delivery`: `zone/3`, `rate/4`, `pickup/3`, `near/2`, `box/3`, a stand-in `courier/2` and `own_rate/4`, and
`offers/3` with `prices/1` for what a cart may choose. A plugin's price is proved with `MishkaCommerce.Test.RateCase`, a courier with
`MishkaCommerce.Test.CarrierCase`.

## A buyer in a test

`import MishkaCommerce.Test.Carts`: `pages_of_the_shop/1`, `browser/2` for a browser with a session of its own, `signs_in_here/2`, and the presses
`adds/4`, `sets/4`, `codes/2`, `writes/2`, `takes/2` and `pays/3`. What the last one answered is `world.last`, and `cart/3` is the cart as a page shows it.
`MishkaCommerce.Test.Provider` stands for a provider that has a page: `start/0`, `pay/2`, `tell/3`.

## Orders in a test

`import MishkaCommerce.Test.Sales`: `sold/3` places a paid order through the real way, `snapshot/2` is what a cart bought, `pay/3` its
money. `moves/3` takes it to a step, `now/2` and `history/2` read it, `assert_at/3` says where it stands. A plugin's step is proved with
`MishkaCommerce.Test.FlowStepCase`, `MishkaCommerce.Test.OrderDocumentCase`.

`import MishkaCommerce.Test.Parcels`: `bought/4` is an order of products of the store with a made-up address, `packs/4` puts it, or a part of it, in a parcel,
`does/4` hands it over and the rest, `numbered/3` and `heard/3` are its courier, `assert_parcel/3` and `parcel/2` read it.

## What a visitor may not learn

A new resource with a `public_` or `my_` read is walked by `test/mishka_commerce/visitor_leaks_test.exs`
at once (AGENTS.md, rule 25). When it names yours, close the field or the relationship; name an exception
only where the visitor reads the same rows anyway.

## Fill the sample stores

The three stores of the design open on the core's three development sites: Kiln and Co. on
`localhost`, the tea shop on `site-a`, the coffee roaster (Arabic) on `site-b`. An area adds its rows
with one module and one line, `def samples, do: [MishkaCommerce.Buyers.Samples]` in its `area.ex`:

```elixir
def run(sample) do
  Samples.fill(sample, "customers", Customer, {"email", :email}, fn row ->
    MishkaCommerce.create_customer!(Map.take(row, ["name", "email"]),
      tenant: sample.site_id,
      actor: sample.actor
    )
  end)
end
```

`Samples.fill/5` makes only what is missing, so the seed runs twice. The data is
`lib/mishka_commerce/dev/data/<store>/<topic>.json`, written from the design by
`develop/mishka_commerce_design/kit2/export-samples.mjs`: change the design or the exporter and run
`node export-samples.mjs`, never the files. `MishkaCommerce.Dev.Samples` has the whole of it.

The people sign in as `owner@localhost.test`, `packer@site-a.test`, `packer2@site-b.test`, with the
password of the core's development accounts.

## What is where

```
lib/mishka_commerce/test/test.ex         MishkaCommerce.Test: setup!/1 for test_helper.exs, and the parts
                                         the world is made of (store/1, actor/2, plug_in/2, answer/3,
                                         hear/2, switch!/3, put!/3, stub_pay/4, watch_telemetry/2, queries/1, most_rows/1)
lib/mishka_commerce/test/case.ex         MishkaCommerce.Test.Case: the sandbox and the imports
lib/mishka_commerce/test/world.ex        stores, people, things, steps, story/1
lib/mishka_commerce/test/assertions.ex   assertions that take the world and answer it
lib/mishka_commerce/test/factory.ex      create!/4 through the resource's own action, unique/1
lib/mishka_commerce/test/plugin_case.ex  the contract of every plugin
lib/mishka_commerce/test/tenant_case.ex  each resource, two stores
lib/mishka_commerce/test/{stand_in,desk}.ex  how a store's stand-in runs beside other tests
test/support/data_case.ex                MishkaCommerce.DataCase: the core's sandbox and factory
test/support/conn_case.ex                MishkaCommerce.ConnCase: a signed-in person on an admin page
test/support/hooks.ex                    the suite's plugins, MishkaCommerce.Test.Hooks.*
test/support/{router,endpoint}.ex        the test host
```

**A new resource** adds a `row/2` clause to `test/mishka_commerce/tenant_test.exs`, which fails by the
resource's name until it has one. The schema test and the authorizer task find it by themselves.

**A payment** is answered by `MishkaCommerce.Test.stub_pay/4`, over mishka_pay's own stand-ins, and is
tried once against the provider's sandbox before a payment stage is called done (#1).

A test hook is named `MishkaCommerce.Test.Hooks.<Name>`, so `test_helper.exs` sweeps the ones a killed
run left registered. Rows a test starts from come from the factory, through the resource's own
action; a test whose subject is the action itself (its policy, its validation) calls the domain's code
interface.

## What is still not async

| What | Why | So |
|---|---|---|
| A page (`MishkaCommerce.ConnCase`) | `localhost` and the "installed" mark are the node's | `async: false`, and few of them: test the rule below the page |
| `MishkaCommerce.Settings.put/4`, `Plugins.switch/4`, `Extensions.install/4` | the settings cache reads the row back in a process of its own, which has no connection of an async test | the test of the write itself is `async: false`; every other uses `setting/3` and `switch/3`, which fill the cache alone |
| `Test.plug_in/1`, `EventCannotRun` | they change an event for every store | use `plug_in/2` or `answer/3` with a store |
