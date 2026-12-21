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

No name is fixed yet; the shape is the rule: an in-memory world, pipeable assertions on effects, a
text view for failures.

## The structure for Mishka Commerce

What exists today:

```
lib/mishka_commerce/test/test.ex     MishkaCommerce.Test, the kit: setup!/1 for test_helper.exs, store/1,
                                     actor/2 (a ready set, a list of names, :nobody, :master), plug_in/2,
                                     switch!/3, put!/3, listen/2, watch_telemetry/2, queries/1
lib/mishka_commerce/test/tenant_case.ex  MishkaCommerce.Test.TenantCase: each resource, two stores
test/support/data_case.ex            MishkaCommerce.DataCase: the core's sandbox and factory
test/support/conn_case.ex            MishkaCommerce.ConnCase: a signed-in person on an admin page
test/support/hooks.ex                the suite's plugins, MishkaCommerce.Test.Hooks.*
test/support/{router,endpoint}.ex    the test host
```

**A new resource** adds a `row/2` clause to `test/mishka_commerce/tenant_test.exs`, which fails by the
resource's name until it has one. The schema test and the authorizer task find it by themselves.

What the next stages add:

- a contract case for each kind of plugin (a carrier, a rate, an order step, an import format);
- a sample world, an order's story and its assertions, in the kit (lane 1.3);
- payments through mishka_pay's own stand-ins, and once against the provider's sandbox before a
  payment stage is called done (#1).

A test hook is named `MishkaCommerce.Test.Hooks.<Name>`, so `test_helper.exs` sweeps the ones a killed
run left registered. Rows a test starts from come from the factory, through the resource's own
action; a test whose subject is the action itself (its policy, its validation) calls the domain's code
interface.

## Rules

1. A feature lands with its test kit functions, contract case and stand-ins, not only its tests;
   the kit follows `Igniter.Test`'s shape (in-memory world, pipeable assertions on effects).
2. Wait on messages and telemetry (`assert_receive`), never `Process.sleep`, retries or a longer
   timeout.
3. `async: true` by default. A test is `async: false` only when it changes something every test sees
   (a plugin on an event), and the reason is written at the top of the module.
4. No network: outside calls go through `Req.Test` stubs or a stand-in; live tests are tagged and
   excluded without their key.
5. Every mix task and installer is tested with `Igniter.Test`, including that a second run changes
   nothing.
6. The suite's setup (registry, repo, Oban, sweep) runs once in `test_helper.exs`, not per test.

## Speed

A slow test is a bug. Every task checks and fixes it:

- Run `mix test --slowest 10` on what the change touched; put the slowest list in the task report.
- A test over about 1 second, or a suite that got slower, is investigated before the commit: why
  (`async: false` without need, a sleep, a real HTTP call, a plugin started per test, a database
  set up per test, a large fixture, a compile in the test) and refactored to be fast.
- What made it slow, if it can come back, becomes a `FRICTION.md` row and then a check.
