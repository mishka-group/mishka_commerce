# Mishka Commerce: the ten most likely ways this ends half done or unsafe

Each risk has the check that catches it. A check is a test, a CI step or a walk named in
[build-order.md](build-order.md); "hope" is not a check. Read with [architecture.md](architecture.md).

Status: current. Written 2026-12-21.

| # | The risk | Why it is likely here | The check that catches it |
|---|---|---|---|
| 1 | **A page looks done but a control does nothing, or shows a made-up number.** | 47 pages, built in parallel from a clickable design whose every number is sample data. A builder copies the board and wires half of it. | Every placeholder is a `# TODO:` and a `TODO.md` line; a CI step fails when `grep -rn "# TODO" lib` and `TODO.md` disagree, and the hardening wave ends with both empty. The walk presses every control with a `data-testid`; a test lists the `data-testid`s of each page and fails on one with no `phx-` binding, link or form. The "one number" test of lane 7.1 reads sales today from four pages. |
| 2 | **One store reads or changes another store's rows.** | Every resource is new; masters read across stores; public reads, jobs and plugins each open a side door. | `MishkaCommerce.Test.TenantCase` reads every resource of the domain and fails until a new one is covered: read, get, count, create and update naming another store's record, and a master on All stores. The authorizer task fails on a resource with no policies. Lane 10.1 lists every action and who may run it. |
| 3 | **A buyer is charged and gets no order, two orders, or the wrong amount.** | Webhook and return race; providers retry; another package on the node gets the same events. | The test of ADR 0007: the same signed event twice with the return in between gives one order, one stock change, one email, one total. An amount or currency mismatch places a held order (test). A foreign tenant's event is ignored with telemetry (test). The truth test against the sandbox before C4 is called done. |
| 4 | **Two buyers get the last unit, or stock drifts from its log.** | Stock is touched by carts, orders, returns, counts, batches, imports and plugins. | The two-process test of ADR 0006, run with `--repeat-until-failure 300` and under `+S 2:2` in lane 10.2. The database checks `held <= on_shelf` and `on_shelf >= 0`. A property test: after any sequence of actions, each `StockLevel` equals the sum of its `StockMove` rows. No form writes a level (the no-hand-markup test plus a policy test). |
| 5 | **A refund is sent twice, or more than was paid.** | A refund is a provider call that can time out and be retried, and two people can press Refund at once. | The refund row's id is the provider reference, with `refunds: :many` (a test retries the job and counts one provider call through the stub). Two refunds at once never pass `total - refunded` (two-process test). The truth test of lane 6.2. |
| 6 | **A failing plugin is treated as no plugin, so a gate is skipped.** | `Hook.call/3` answers the unchanged input when a plugin raises unless `raised:` is passed, and has no time limit. | `PluginRun.ask/4` is the only caller for a `before_` event: `safe_failures_test.exs` fails on a `Hook.call` of a `commerce:*` event anywhere. The first refusal ends the walk. Each question has two tests in its lane: a plugin refuses, and a raising plugin refuses. The base test covers exit, time-out and cannot-run. |
| 7 | **A switched-off plugin, or absent Automation, leaves a dead button, card or setting.** | Parts come from 90 places; Automation and a digital goods package are optional. | The test of lane 7.3: one test plugin adds a step, a filter, a card and a report; all four go when it is off for the store and stay for another store. CI compiles and runs the suite with Automation absent. `Automation.usable?/1` false is walked on every page that has "Ask Automation". The proof of lane 9.4 ends with the package removed. |
| 8 | **A guest reads or changes someone else's cart, order or document; or a secret or personal data leaks.** | Public blocks run events as a guest; emails carry links; keys, addresses and emails pass through jobs, broadcasts, logs and telemetry. | Policy tests, not hidden buttons: a guest with any forged param reads no other cart; a buyer reads only their own orders; a draft product is unreadable. Signed tokens have one salt per purpose and an age, tested past their age. A test captures logs, broadcasts and telemetry of a full checkout and greps for the test key, email and address. Sensitive attributes are checked by a test that reads the resources' DSL. `mix sobelow` and lane 10.1. |
| 9 | **Parallel lanes overwrite each other, or work stays in a worktree or an upstream branch nobody merged.** | Four builders, many repos, PRs that stay open, and Commerce on `master` with no PR to review it. | Lanes own folders (ADR 0003) and shared files only fold; a lane's handoff lists the files it touched, and the coordinator fails a lane that touched a file outside its list (`git diff --stat` against the list). Before a wave closes: every worktree removed, `git status` clean, `master` not ahead of origin, and for each upstream repo one branch with one PR. Commerce passes `mix ci` against Hex at every commit, so an open upstream PR never breaks `master`. |
| 10 | **Tables and forms are written by hand "just this once", pages drift from the design, and the suite turns slow so people stop running it.** | A custom look is faster to hand-write than to make a gervaz template; there are 47 pages to compare; the suite will hold thousands of tests. | The no-hand-markup test and the routes check of lane 1.2, in `mix ci`. The compare step of every lane's walk, and the full sweep of lane 10.3 in every real state. `mix test --slowest 10` in every report, a test over a second is a finding, `async: false` needs its written reason, and lane 10.2 fails the wave on any test over a second. |

## Smaller risks, each with its check

- **A number means two things on two pages.** `MishkaCommerce.Numbers` is the only reader (a credo
  check fails on an aggregate over `Order` money fields outside it), and its moduledoc holds the one
  definition of "sales".
- **Day totals drift from the orders.** The nightly rebuild compares and reports
  `[:commerce_numbers, :drift]`; a test plants a drift and sees it repaired.
- **An erase leaves a copy.** A test erases a buyer, then greps every table and the event log for
  the email (ADR 0012).
- **The kit bundle is edited by hand or by two lanes.** It is built from `priv/kit_src/`; CI runs the
  build with `--check` and fails on a difference.
- **An event name is spelled twice.** A test compares `MishkaCommerce.Events` with every
  `"commerce:` string in `lib/` and fails on one that is not in the module.
- **The private stays private.** A CI grep fails on the name of any sibling package that is not
  public, in the code, the docs and the commit message.
