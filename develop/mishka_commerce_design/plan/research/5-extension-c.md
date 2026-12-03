Research 5 of 5: the payment SDK, Mishka Automation and the rules files.

Issue numbers of other repos are written "no. N" so they do not link to issues here.

## 5. mishka_pay (`E/mishka_pay`, master `7b92ff3`; a public repo)

The model:
- A provider is a mishka_installer plugin.
- Keys come from the host at runtime, per tenant.
- Every call answers a struct or a `MishkaPay.Errors` exception.
- The provider is the source of truth.
- Changes are announced as installer events.

All calls are functions of `MishkaPay` (`E/mishka_pay/usage-rules.md`, "The calls").

| Shop need | What exists | Modules |
|---|---|---|
| Providers | Stripe (full) and PayPal (small set: `[:checkout, :refund, :subscription, :plan_price_update, :webhook, :raw_request]`) | `MishkaPay.Providers.Stripe`, `MishkaPay.Providers.PayPal`, contract `MishkaPay.Provider`, `MishkaPay.ProviderKit`, 43 capabilities |
| Checkout | hosted or `ui_mode: :embedded`; `mode: :payment \| :subscription \| :setup`; `expire_checkout/3`; `payment_methods:`, `locale:`, `terms:`, `fields:`, `expires_at:` | `MishkaPay.Checkout`, `MishkaPay.checkout/1`, `fetch_checkout/3`, `return_checkout_id/2` |
| Payment intent (own card form) | `create_payment_intent/1`, `confirm_payment_intent/4`, `create_setup_intent/1` | `MishkaPay.PaymentIntent`, `MishkaPay.SetupIntent` |
| Authorize, then capture | `capture: :manual`, `capture_payment/4` (all or part), `cancel_payment/3` | `MishkaPay.Payment` |
| Shipping at checkout | `shipping_countries:`, `shipping_rates:`; read back `:shipping_address`, `:shipping_rate_id`, `:amount_shipping` | `MishkaPay.ShippingRate`, `MishkaPay.Address` |
| Refunds | `refund/1`, `fetch_refund/3`, `list_refunds/3`; tenant rule `:refunds` `:once` / `:many` | `MishkaPay.Refund` |
| Webhooks | Plug with raw body and signature, per-tenant path, secret rotation (`:webhook_secrets`), inbox, replay | `MishkaPay.Webhook`, `MishkaPay.Event`, `MishkaPay.Events`, `replay_events/3`, `list_events/3` |
| Per-site keys | `mishka_pay:credentials` answered by a host plugin; also `:merchant_of_record`, `:automatic_tax`, `:account_id` per tenant | `MishkaPay.Credentials` (`use MishkaPay.Credentials`) |
| Platform fee | `destination:`, `on_behalf_of:`, `application_fee:` (one-time) or `application_fee_percent:` (subscriptions); `list_application_fees/3`, `refund_application_fee/4`; connected accounts on Accounts v2; `account_link/1`, `login_link/3`; transfers | `MishkaPay.ConnectedAccount`, `MishkaPay.ApplicationFee`, `MishkaPay.Transfer` |
| Tax delegation | `automatic_tax: true` (Stripe Tax); `merchant_of_record:` (Stripe Managed Payments, which "sells no shipped goods"); `tax_code` per price; `tax_behavior` `:inclusive` / `:exclusive`; `calculate_tax/1` + `record_tax/4` outside a checkout; manual `TaxRate`; registrations; tax settings; customer tax ids | `MishkaPay.TaxCalculation`, `MishkaPay.TaxRate`, `MishkaPay.TaxSettings`, `MishkaPay.Customer.TaxId` |
| Subscriptions | checkout mode, change with proration and preview, pause and resume collection, cancel, schedules, portal, meters and usage | `MishkaPay.Subscription`, `MishkaPay.Subscription.Schedule`, `MishkaPay.PortalSession`, `MishkaPay.Meter`, `MishkaPay.Usage` |
| Invoices | fetch, list, draft, finalize, send, pay out of band, void; invoice items; credit notes | `MishkaPay.Invoice`, `MishkaPay.CreditNote` |
| Payouts and balance | `fetch_balance/2`, `list_balance_transactions/3` (fee and net per payment), `list_payouts/3`, `create_payout/1`, payout schedule and destinations | `MishkaPay.Balance`, `MishkaPay.Balance.Payout`, `…PayoutSchedule`, `…PayoutDestination` |
| Test mode | `mode: :test` in the keys; file seller keeps a sandbox and a live key set per site (`MishkaFileSeller.KeySets`, tenant `{site_id, slot}`); Stripe test clocks; `MishkaPay.Check.run/1` | `MishkaPay.Test`, `MishkaPay.ProviderCase`, `MishkaPay.Test.PayPal` |
| Risk signals | `Payment.risk_level`, `risk_score` (Stripe Radar); early fraud warnings and fraud reviews (`list_fraud_warnings/3`, `approve_fraud_review/3`); disputes with evidence and file upload | `MishkaPay.Payment.FraudWarning`, `MishkaPay.Payment.FraudReview`, `MishkaPay.Dispute`, `MishkaPay.File` |
| Catalog at the provider | products, prices, coupons, promotion codes, payment links, features and entitlements | `MishkaPay.Product`, `MishkaPay.Price`, `MishkaPay.Coupon`, `MishkaPay.PaymentLink`, `MishkaPay.Feature` |
| Customers | create, update, delete; saved payment methods; store credit (`adjust_customer_balance/5`) | `MishkaPay.Customer` |
| Ash layer | `extensions: [MishkaPay.Ash.Resource]`, `mishka_pay do kind … end`; kinds `:inbox, :payment, :subscription, :customer, :dispute, :product, :price, :coupon, :promotion_code, :payment_link, :invoice, :webhook_rejection`; `MishkaPay.Ash.listeners(domain)` makes the webhook listeners | `E/mishka_pay/usage-rules/ash.md` |
| Anything not modelled | `MishkaPay.request/1` | `MishkaPay.RawRequest` |

**Missing or not found for a shop.** I searched `lib/`, the usage rules and the issue list; the repo has no open issue, so nothing is planned in the open.
- **Providers.** Only two exist: no Mollie, Adyen, Square or regional gateways. PayPal has no `:capture`, `:dispute`, `:shipping`, `:tax`, `:customer`, `:intent`, `:connect`, `:payout` or `:fraud`.
- **Offline payment.** No cash on delivery, bank transfer, pay at pickup or purchase order. File seller built bank transfer itself (`MishkaFileSeller.BankTransfer`, orders with `provider == "manual"`).
- **Orders and carts.** No order or cart concept, no stock hold, no fulfilment, no label buying, no carrier rates. The SDK only passes fixed shipping rates to the checkout.
- **Gift cards.** None; store credit exists only as the provider's customer balance.
- **In-person payments** (Terminal, POS): not found.
- **Wallet domain registration** (Apple Pay domain): not found.
- **Instalment or buy-now-pay-later messaging:** not found.
- **Multi-capture or incremental authorization:** not found; there is one capture, all or part.
- **Tax outside Stripe.** Outside calculators (Avalara, TaxJar, Anrok, Quaderno) are only an open file_seller issue (no. 52), as plugins of the extension and not of the SDK.
- **Merchant of record** cannot sell shipped goods (written in `MishkaPay.Checkout`), so a shop of physical goods needs Stripe Tax or its own rates.
- **A platform fee** needs Stripe Connect (`:connect`); PayPal has no equivalent.

---

## 6. mishka_automation: how another extension plugs in

Read from `origin/master` (merged 2026-12-02). The domain is `MishkaAutomation` (`use Ash.Domain`), and every row is per site.

**Expose a step** (a thing a workflow can do):
```elixir
defmodule MyShop.StepTypes.Refund do
  use MishkaAutomation.StepType, key: "my_shop.refund", kind: :tool, effect: :outside,
    outcomes: ["ok"], settings: MyShop.StepTypes.Refund.Settings   # a guarded_struct module
  def label, do: gettext("Refund an order")
  def summary, do: gettext("…")
  def run(%{settings: settings, input: input}, context), do: {:ok, %{outcome: "ok", output: %{}}}
end

defmodule MyShop.AutomationStepTypes do
  use MishkaInstaller.Event.Hook, event: "automation:step_types", initial: %{priority: 50}
  def call(%{types: types} = data), do: {:reply, %{data | types: types ++ [MyShop.StepTypes.Refund]}}
end
```
- A step type is a Jido 3 Action.
- `kind` is one of `:auto | :ai | :tool | :check | :human | :agent | :branch`.
- `effect` is one of `:none | :undoable | :outside | :permanent`; the autonomy level reads it.
- `run/2` may answer `{:ok, %{wait: %{until: dt}}}` or `{:ok, %{wait: %{decision: map}}}` (a decision card for a person).
- The context carries a stable `run:step:visit` key, so a repeat does nothing.
- Core step types per no. 45: `http`, `health_check`, `delay`, `condition`, `approval`, `question`. The files in `lib/mishka_automation/step_types/` also include `fan_out`, `for_each`, `join`, `recover` and `human`.
- Registry: `MishkaAutomation.StepTypes.all/0`, `fetch/1`.

**Expose a trigger.** There are two ways (`MishkaAutomation.Triggers.Events` moduledoc; its own example is a shop):
```elixir
defmodule MyShop.AutomationEvents do
  use MishkaInstaller.Event.Hook, event: "automation:trigger_events", initial: %{priority: 50}
  def call(%{events: events} = data),
    do: {:reply, %{data | events: events ++ [%{key: "shop:order:after_paid", label: "Shop: an order is paid"}]}}
end

defmodule MyShop.OrderPaid do
  use MishkaInstaller.Event.Hook, event: "shop:order:after_paid"
  def call(order, meta) do
    MishkaAutomation.Triggers.heard("shop:order:after_paid", order, meta)
    {:reply, order}
  end
end
```
- `heard/3` queues every trigger of the record's site that listens. "The cost when no trigger listens is one indexed read."
- A wholly new kind of trigger is `@behaviour MishkaAutomation.TriggerType` on `automation:trigger_types`, fired with `MishkaAutomation.Triggers.fire/2`.

**Start work from an extension**
- **A named signal:** `MishkaAutomation.signal(site_id, name, payload \\ %{}, opts \\ [])`. It delegates to `MishkaAutomation.Triggers.signal/4`, and `opts[:event_id]` de-duplicates. Every workflow of the site with a "signal" trigger on that name starts.
- **A run by hand:** `MishkaAutomation.start_run`, the code interface of `MishkaAutomation.Run` action `:start`. It accepts `[:workflow_id, :input, :sandbox, :reason]`, and the actor becomes `started_by`.
- **A ready workflow:** `@behaviour MishkaAutomation.Template` on `automation:templates` (`key, label, summary, settings, group, source, icon, tint, needs, sample_input, draft/1`).

**Other points** (`MishkaAutomation.Plugins`):
- lists a plugin adds to: `automation:connection_kinds`, `automation:card_classes`, `automation:group_modes`, `automation:join_rules`, `automation:failure_rules`, `automation:fallbacks`, `automation:step_families`;
- the step pipeline: `automation:step:before_run`, `:after_run`, `:on_error`;
- `automation:run:before_start`.

"Another extension never listens" on Automation's Ash signals, only on installer events.

**Open order steps for Commerce.** A plugin step of the shop's order flow is the shop's own installer event. "Each step can start Automation workflows" maps to either `Triggers.heard/3` on that event or `MishkaAutomation.signal/4`.

**AI is plan-only.** Not found in code: any AI step type, a model provider, a budget, or the "one small Elixir API" of no. 45. `mix.exs` has `jido` and `ash_ai`, but nothing calls a model yet. What plan issue no. 45 says (quote it when writing "AI help goes through Mishka Automation"):
- "A plugin developer uses a small API and never deals with a model. Automation does the AI part."
- One function, "ask a model": "the prompt, the values, an optional output schema, the actor, the site and a job name such as `blog.summarize`. It answers `{:ok, result}` … or `{:error, reason}`."
- "It is a run with one AI step (`ai.generate` or `ai.extract` of Stage 2, no. 18)".
- "The site picks the model for a job name in Settings… An extension names the job and never a model."
- "No tool loop and no outside action in this call. An extension that needs tools or an approval ships a workflow (a template) and starts a run."
- "Automation is an optional dependency of the extension. The extension compiles and runs without it."
- "One function says whether Automation can be used for a site… Every other function of the API answers `{:error, :not_available}`", and the extension uses that "to show or hide its AI button".
- For something the AI and workflows can do, the developer writes "An Ash action and one line in the Ash AI `tools` DSL" and gets "A workflow step, a tool for agents and bots, and an MCP tool, with permissions, policy, log and budget". Whether Ash AI `tools` or `ash_jido` is the single declaration is the Stage 0 spike (no. 3).
- The plan stages for this are Stage 2 (no. 18: AI steps, models, budgets) and Stage 3 (no. 19: tools and the MCP hub).

So a Commerce issue can state the contract (job name, optional dependency, absent without Automation), but must mark it "needs mishka_automation#18", because the function names do not exist yet.

---

## 7. Rules files a plan for a new extension must respect

Files read:
- `E/mishka_file_seller/AGENTS.md` (98 KB);
- `E/mishka_pay/AGENTS.md` (3 KB) and `usage-rules.md`;
- `E/mishka_cms/AGENTS.md` (the host; core has none);
- `E/mishka_automation/AGENTS.md` and `docs/contracts.md`;
- the shared skill `.claude/skills/mishka-code-design/` (SKILL.md and 7 references; the newest copy is file seller's).

**Issue contract**
- Title: `<Area>: <what a person can do when it is done>`.
- Body, in order:
  - `Part of #N`;
  - **Goal** in one or two lines;
  - **Steps** as checkboxes;
  - **Done when** as checkboxes, "each one a test, a receipt or a picture that proves it";
  - **Who** (which model writes, which checks; in file seller's contract);
  - the design picture of the page. "Never a link to the design canvas."
- An issue is never closed with an open "Done when" item; that item moves to a named issue first.
- The closing comment is `✅ Done in <link>`, a table Done when / Proof, and `Left over: #M`.
- A library bug issue carries example code in a fenced block, the workaround used today, and one `Done when`.
- Labels and milestone are set when the issue is opened. Blocking is body text plus a GitHub dependency. A step is a GitHub sub-issue. Changed decisions are dated additions (section 1.3).
- The plan is issues in the repo the work changes: "a plan issue with sub-issues, research as comments".
- The issue of a page is the single source of truth and wins over the design.

**PR and commit contract**
- One open PR per repo; each task is one commit in it. A new branch is made only when none is open, with `--no-track`.
- Only the owner merges, releases or deploys.
- PR title in commit style. Body: `## 👀 At a glance` with a Mermaid diagram, one row per problem (**Before / Now / Test it**), one checks line, and `Fixes #N` or `Part of #N`.
- Commit: `type(scope): what the code now does`, related files staged by path. No step numbers, tool names or "findings".

**Build rules a plan must not contradict**
- Ash for all data, rules and work; AshOban for jobs. No Ecto query or context module, and no business logic in a LiveView.
- Extension first: the core gets at most a mishka_installer event. Nothing in core or host names the extension, so removing the package removes everything.
- Plugin-based everywhere: every place another package may want other logic fires an event.
- mishka_gervaz for every admin table and form; a custom template when the stock one cannot draw it.
- Table rows by streams, reads async, page by page. Count the queries a change adds.
- `Phoenix.LiveView.JS` before a JS hook. CSS and JS are parsed with igniter_css and igniter_js.
- guarded_struct inside the Ash resource (`guardedstruct do auto_wire true`).
- No `rescue`, `try` or `catch` on a hot path, and no GenServer `handle_call` bottleneck.
- Migrations and snapshots only by `mix ash.codegen <name>`, never by hand.
- Projects, dependencies and resources are generated with Igniter tasks (host and Automation rule).
- Every macro is a Spark DSL (host rule 9). After a DSL change, run `mix spark.formatter` and `mix spark.cheat_sheets`.
- Newest dependency versions; no comments on deps in `mix.exs`.
- No backward-compatibility code (first release, fresh installs).
- Public pages are kit components plus installer-made CMS pages, never `routes(:public)` LiveViews.
- Every row is per site. A master sees all sites and changes one, and every form works for both.
- Errors an admin sees are short human sentences through gervaz; raw errors go only to the log.
- Private names never go into a public repo (mishka_pay and mishka_cms are public).
- No secrets in files, issues, commits or chat. Provider keys live in the site's settings, sealed.

**Tests and CI**
- No sleeps, retries or bigger timeouts: wait on messages and telemetry. `async: true` by default.
- Tests run against the real external system (Stripe or PayPal sandbox); stand-ins replay recorded answers.
- A payment stage is not done before the truth test has run once (`mix test --only stripe_live`).
- The extension ships a test kit in `lib/` for its users, and a contract case per plugin kind. `MishkaPay.Test` and `MishkaPay.ProviderCase` are the model.
- Locally: only touched tests, `mix compile --warnings-as-errors` and `mix format`.
- On GitHub: the full `mix ci` (hex audit, compile, format, credo, Credence, authorizer check, sobelow, deps audit, dialyzer, ex_dna, tests).
- Browser tests act like a real user and read the server log and console. Every control has a `data-testid`.
- The loop:
  - read state as text before acting;
  - prove the result with something independent afterwards;
  - every guess is a row in `FRICTION.md`, and a stage ends with `FRICTION.md` empty;
  - the model that checks never wrote the code.

**Docs and naming**
- `@moduledoc` and `@doc` only, no comments in bodies. Say what a developer needs, never history.
- One vocabulary per repo, and the same entry point name for modules of one kind.
- `GLOSSARY.md` words in Automation and the host: Site, Master user, Site user, Global record.
- mishka_pay: `usage-rules.md` is the public contract and changes in the same commit as the code (`mix mishka_pay.usage_rules` fails on a name that does not exist). A package ships `usage-rules.md` so agents use it correctly.
- README: other Mishka products by page title, linked to mishka.tools; no link to the plan issue; planned work as a checkbox list.
- CHANGELOG: the heading is the plain version; a first release lists only "Initial version".
- Task end: a handoff file `docs/handoffs/YYYY-MM-DD-<task-slug>.md` (host and Automation).
- Licence headers: SPDX on every file. File seller uses `LicenseRef-Mishka-Commercial`; Automation, core and mishka_pay use `Apache-2.0`. Which one Commerce takes is an owner decision.

---

## 30-line summary

2. `mishka_file_seller_rebuild` is gone; the rebuilt extension is `E/mishka_file_seller` master (572 files) and is the newest pattern.
3. `mishka_cms_core` has no AGENTS.md or CLAUDE.md; the host `mishka_cms/AGENTS.md` and the `mishka-code-design` skill carry the rules.
4. The local `mishka_automation` is behind GitHub: PR no. 89 merged today, so the engine exists; I read it from `origin/master`.
5. All three plan repos use real GitHub sub-issues plus `Part of #N` in the body; none uses task lists for the hierarchy.
6. Every sub-issue ends with "Done when", provable by a test, a log line or a picture.
7. File seller style: `Plan:` / `Stage F<n>:` / `Page: <Name>: <sentence>` / `Design:` / `Research:`, with labels plan, stage, page, design, research and an area label.
8. File seller plan sections: What it is, What it covers, Pages and their issues, Stages and order of work, What Mishka CMS must add first, Rules for every stage, Open with the owner.
9. File seller stage: `Part of`, Needs, Pages, then Goal, Steps and Done when as checkboxes, about 22 lines.
10. File seller page: 14 fixed sections from "What it is for" to "Done when", then the pictures block, about 120 lines.
11. Automation style: `Stage N:`, `Admin page: …`, bare step titles; triage labels plus milestones 0.0.1-0.0.10; `Blocked by #N` also set as a GitHub dependency.
12. Automation's `docs/contracts.md` is the newest written contract: existing labels only, milestone per version, dated additions instead of rewrites.
13. Migration style is the shortest: Problem, Proposal with mermaid, Order of work, Not planned; sub-issues of about 10 lines with one bold Done when.
14. Pictures sit between `<!-- design-pictures:start/end -->` markers as `<img>` tags from `github.com/user-attachments/assets/`; never the canvas link.
15. mishka_commerce has only default labels and no milestones, so labels and milestones are an open choice.
16. An extension is an Ash domain with `MishkaGervaz.Domain`, flat resources, and one `Application.plugins/0` list grouped by event.
17. One site per row comes from a policy fragment: attribute multitenancy on a private `site_id`, plus `:master_read` for a master on All sites.
18. Install is the `installer:extension:install` plugin plus `Provision.manifest/0` through `ExtensionProvision.ensure!/4`; `installer:seed` parts carry `id`, `envs` and `default`.
19. Admin pages are gervaz tables and forms in the resource DSL; real `:tabs` forms (coupon_form, product) and a real `:wizard` form (paypal_wizard_form) exist.
20. Custom table templates, a form UI adapter and a custom field type live in the extension's `_web` folder.
21. Public pages are a `mishka.ui_kit.bundle.v3` kit plus installer-made CMS pages found by `extra["record"]`; public routes are for actions only.
22. Settings are `Settings.define/3` on `settings:register` with `scope: :site`; secrets are sealed; permissions are `admin:dashboard:<ext>:<area>`, written once.
23. Activity has no write call: use AshEvents with the extension's EventLog (found by core), or a `UnionSource` on `activity:sources`.
24. Notices go through `MishkaCmsCore.Notify.deliver/2`, mail through `Mail.email/2 |> Mail.deliver/2`, search through `topbar:search`, the bell through `topbar:needs`.
25. A dashboard card is `Dashboard.Widget.builder/1` on `dashboard:widgets`; the customize UI lives in the dashboard page, so reusing it on the Commerce Overview likely needs a core issue.
26. A plugin point is `Hook.call(event, payload)`; plugins run by priority 1..100, `{:reply, :halt, state}` stops the chain; `PluginRun.call/3` adds a time limit.
27. mishka_pay covers checkout, intents, capture, shipping rates, refunds, webhooks, per-site keys, Connect fees, Stripe Tax, subscriptions, invoices, payouts and Radar.
28. mishka_pay lacks for a shop: more providers, offline payments, order/cart/stock/fulfilment, gift cards, POS, carrier rates; PayPal is a small set.
29. Automation takes steps on `automation:step_types`, trigger events on `automation:trigger_events` with `Triggers.heard/3`, and starts work with `MishkaAutomation.signal/4` or `start_run`.
30. AI through Automation is plan-only (no. 45, no. 18): quote the contract (job name, optional dependency, `{:error, :not_available}`) and mark it as waiting on those issues.