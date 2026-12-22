# Testing: a structure that helps build the feature

Tests here are not a check of one output after the fact. Each feature comes with the test structure
that makes it easy to build, change and prove: a test kit, contract cases, stand-ins and fixtures,
as Mishka Pay and Igniter do. Read this page before writing the first test of a feature.

## Learn from

| Pattern | Where | What to copy |
|---|---|---|
| A test kit shipped in `lib/` for the package and for every project that uses it | `mishka_pay/lib/mishka_pay/test.ex` (`MishkaPay.Test`) | `setup!/0` in `test_helper.exs`; `start_plugin!/1`, `await_plugin!/1` (waits on mishka_installer's message, never sleeps); `put_keys/3`, `stub_http/1` per test process through `$callers`, so tests stay `async: true`; `sweep!/1` to clean what a killed run left |
| A contract case every plugin passes, ours and a project's | `mishka_pay/lib/mishka_pay/provider_case.ex` (`use MishkaPay.ProviderCase, provider: …`) | one `use` line runs the whole contract; each stage adds its operations' contract to the case |
| Stand-ins for outside services | `mishka_pay/lib/mishka_pay/__test/` (`MishkaPay.Test.PayPal`), `test/support/stripe/stripe_mock.ex` | answer as the real service does, with no keys and no network; live tests run only when their key is set (tags excluded in `test_helper.exs`) |
| Test resources and plugins | `mishka_pay/test/support/` (`ash/`, `providers/`, `listeners/`, `gates/`, `credentials/`) | small real Ash resources and plugins made for tests, a `DataCase` with the SQL sandbox |
| Testing a mix task or installer | `mishka_pay/test/mix/tasks/mishka_pay.install_test.exs`, Igniter's `Igniter.Test` (https://igniter.hexdocs.pm/Igniter.Test.html) | `phx_test_project()` / `test_project()`, `assert_creates/2`, `assert_has_patch/3`, `assert_unchanged/1`; run twice, assert nothing changes; all `async: true`, no files written |

## Learn how Igniter built its own test framework, and build ours the same way

Igniter did not test its tasks by their output files. It made a test framework for itself,
`Igniter.Test` (source: `deps/igniter/lib/igniter/test.ex`, docs:
https://igniter.hexdocs.pm/Igniter.Test.html), and every Igniter task is tested with it. Read the
source before writing our kit. What it does, and what ours copies:

| Igniter.Test | What it gives | The shape for ours (`MishkaCommerce.Test`) |
|---|---|---|
| `test_project(files: …)`, `phx_test_project()` | a whole project in memory, nothing on disk, `async: true` | one call that makes a store: a site, its actors, its plugins and a few products in the sandbox |
| every assertion takes the igniter and returns it | tests read as one pipe | place an order, pay it, move it a step, assert each, in one pipe |
| `assert_creates`, `assert_has_patch`, `assert_moves`, `assert_rms`, `refute_creates`, `assert_unchanged` | assert on the effect, as a diff, not on the whole output | assert on stock moves, order lines, notices and events, not on a whole struct |
| `assert_has_notice`, `assert_has_warning`, `assert_has_issue`, `assert_has_task` | what the task told the user and queued | what the store was told, what was refused and why, which job was queued |
| `apply_igniter/1` | carry the result into the next step of the test | go on from the rows, as after a restart |
| `diff/1`, `puts_diff/1` | show what changed when a test fails | the story of an order as text, line by line |
| run twice, `assert_unchanged` | proves the task is idempotent | the same webhook twice makes one order |

The names are fixed now, in the next section; the shape is still the rule for what an area adds.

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

A product kind is proved with `use MishkaCommerce.Test.ProductKindCase, plugin: MyShop.Voucher`.

A source of texts is proved with `MishkaCommerce.Test.TextsCase`, a source of rates with
`MishkaCommerce.Test.MarketCase`. `MishkaCommerce.DataCase.rules!/0` defines a few switches for the card "Rules of the
store". A name in a sentence stands between marks of direction: compare it with `ConnCase.unmarked/1`.

## Products in a test

`import MishkaCommerce.Test.Catalogue`: `draft/3` and `live/3` make a product through its real action,
`variant/3` finds one of its variants, `save/3` saves it as the person who is there.

## Buyers in a test, and two at once

`import MishkaCommerce.Test.Buyers`: `customer/3` (with `address:`, `note:`, `credit:`), `credit/3`, `agrees/3`,
`account/3` for a person who signs in on the shop, and `signs_in/2`. A rule that rests on a lock or a unique index
is proved with `MishkaCommerce.Test.AtOnce`: `committed/1` runs on real connections and deletes what it made,
`run/2` does one thing several times at the same moment. Take the lock out once and see the test fail.

## Discounts in a test

`import MishkaCommerce.Test.Offers`: `discount/3`, `segment/3`, `price/3`, `buys/4` and `cancels/2`. A plugin's kind is proved with
`MishkaCommerce.Test.DiscountKindCase`, a plugin's condition with `MishkaCommerce.Test.SegmentFieldCase`.

## A page that is done

After a press, `ConnCase.at_rest/1` waits until the page has no message and no async left, however many it takes from a form to the
page and on to a table. Never count renders.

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

## The structure for Mishka Commerce

```
lib/mishka_commerce/test/test.ex         MishkaCommerce.Test: setup!/1 for test_helper.exs, and the parts
                                         the world is made of (store/1, actor/2, plug_in/2, answer/3,
                                         hear/2, switch!/3, put!/3, stub_pay/4, watch_telemetry/2, queries/1)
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

## Rules

1. A feature lands with its test kit functions, contract case and stand-ins, not only its tests;
   the kit follows `Igniter.Test`'s shape (in-memory world, pipeable assertions on effects).
2. Wait on messages and telemetry (`assert_receive`), never `Process.sleep`, retries or a longer
   timeout.
3. `async: true` by default. A test is `async: false` only when it changes something every test sees
   (the table above), and the reason is written at the top of the module.
4. No network: outside calls go through `Req.Test` stubs or a stand-in; live tests are tagged and
   excluded without their key.
5. Every mix task and installer is tested with `Igniter.Test`, including that a second run changes
   nothing.
6. The suite's setup (registry, repo, Oban, sweep) runs once in `test_helper.exs`, not per test.

## Speed

A store costs about 16 ms and 23 queries, with a person in it 18 ms and 28. The first use of an event in
a run compiles it once, some 40 ms. A test asks for the stores it needs and no more.

A slow test is a bug. Every task checks and fixes it:

- Run `mix test --slowest 10` on what the change touched; put the slowest list in the task report.
- A test over about 1 second, or a suite that got slower, is investigated before the commit: why
  (`async: false` without need, a sleep, a real HTTP call, a plugin started per test, a database
  set up per test, a large fixture, a compile in the test) and refactored to be fast.
- What made it slow, if it can come back, becomes a `FRICTION.md` row and then a check.
