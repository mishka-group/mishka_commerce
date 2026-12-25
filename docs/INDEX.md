# Mishka Commerce: handbook index

Short pages for people and agents. Each one stands on its own, names the code it describes, and says whether it is
current. A page that is not reachable from here fails `test/mishka_commerce/agent_files_test.exs`.

## The rules

| Page | Holds | Status |
|---|---|---|
| [../AGENTS.md](../AGENTS.md) | the agent rules: what to read first, the hard rules, the loop | current |
| [the `mishka-code-design` skill](../.claude/skills/mishka-code-design/SKILL.md) | how Mishka code is written; comes before everything else | current |
| [the `verify` skill](../.claude/skills/verify/SKILL.md) | see a change working as a person would | current; its start from nothing was not run yet |
| [the `mishka-localize-image` skill](../.claude/skills/mishka-localize-image/SKILL.md) | languages and pictures: which call of the core, Localize, localize_web and Image, and how to test it | current |
| [../REVIEW.md](../REVIEW.md) | what matters in a review here | current |
| [../dependency-rules.md](../dependency-rules.md) | links to the usage rules of every dependency; made by a tool | current |
| [STRUCTURE.md](STRUCTURE.md) | all our repos and what each is for, and the tree of this one | current |
| [principles/README.md](principles/README.md) | how we write Elixir in any project, one topic a page | current |
| [contracts.md](contracts.md) | fixed shapes: when a landing is done, report, commit, PR, issue, handoff | current |
| [guardrails.md](guardrails.md) | every check, the tool that runs it and what it catches | current |
| [guides/payments-test-keys.md](guides/payments-test-keys.md) | for a seller: trying the shop with test keys, step by step | current |
| [../GLOSSARY.md](../GLOSSARY.md) | the words this project uses | current |
| [../FRICTION.md](../FRICTION.md) | the guesses log and what catches each one now | current |
| [../TODO.md](../TODO.md) | placeholders and known gaps | current |

## An area: read its guide before you change it

| Guide | Area | Status |
|---|---|---|
| [agents/catalogue.md](agents/catalogue.md) | products, variants, sets, collections, and their pages | current |
| [agents/buyers.md](agents/buyers.md) | customers, consent, credit, merge | current |
| [agents/stock.md](agents/stock.md) | what is held and on the shelf, and what carts and orders call | current |
| [agents/carts.md](agents/carts.md) | the cart, the checkout, the press to pay, the thanks, and the snapshot of each attempt | current |
| [agents/pay.md](agents/pay.md) | getting paid: the calls the other lanes use, what must stay true, the traps | current |
| [agents/offers.md](agents/offers.md) | discounts and segments, and what carts and orders call | current |
| [agents/orders.md](agents/orders.md) | orders, how one is placed, the steps they go through, and what the later lanes call | current |
| [agents/delivery.md](agents/delivery.md) | zones, rates, pickup, local delivery, couriers, the one call of the checkout, and parcels: packing, hand-over, tracking | current |
| [agents/returns.md](agents/returns.md) | what buyers send back: asking, the answer, the shelf, the money, credit notes, reasons and ways | current |
| [agents/custom.md](agents/custom.md) | custom fields, record types and rules | current |
| [agents/money.md](agents/money.md) | every amount: its type, sums, filters, rounding, words, and the traps | current; an area moves to it one at a time |
| [agents/store.md](agents/store.md) | the store, settings, languages, currencies | current |
| [agents/storefront.md](agents/storefront.md) | what a visitor sees: blocks, pages, search, feeds, SEO, and what the cart gets | current |
| [agents/io.md](agents/io.md) | import and export: the runs, the files, a list and its columns, formats and sources | current |
| [agents/numbers.md](agents/numbers.md) | day totals, every sum of a page, the Overview, the bell, the search at the top | current |
| [agents/extend.md](agents/extend.md) | the list of plugins, their switch, runs and settings; API keys and webhooks | current |
| [agents/mail.md](agents/mail.md) | the emails: which there are, how one is sent once, the page Emails | current |
| [agents/tables-and-forms.md](agents/tables-and-forms.md) | our gervaz adapter, templates, field types, windows | current |
| [agents/events-and-plugins.md](agents/events-and-plugins.md) | firing an event, adding a place or a kind | current |
| [agents/test-kit.md](agents/test-kit.md) | what a test has at hand | current |

Every other area holds only its `area.ex` and `domain.ex`: its guide comes with its lane.

## How a kind of work is done

| Page | Holds | Status |
|---|---|---|
| [agents/working.md](agents/working.md) | clones, servers, the design's checks, a browser check, gaps, code to learn from | current |
| [agents/extension-wiring.md](agents/extension-wiring.md) | how the extension joins the CMS: hooks, routes, sidebar, install | current |
| [agents/admin-pages.md](agents/admin-pages.md) | the shape of an admin page, which template it takes, places, the core's pieces | current |
| [agents/ash.md](agents/ash.md) | the Ash ecosystem: what we use, what we do not yet, and why | current |
| [agents/guarded-struct.md](agents/guarded-struct.md) | how every struct is declared | current |
| [agents/words.md](agents/words.md) | text a person reads: gettext, messages, kept text | current |
| [agents/generators.md](agents/generators.md) | Igniter tasks, macros and DSLs | current |
| [agents/testing.md](agents/testing.md) | why tests have this structure, and the rules | current |
| [agents/insider.md](agents/insider.md) | watching a running dev node with `insider-lab` | current |
| [agents/recon.md](agents/recon.md) | one question to a running node, the calls of a function | current |
| [agents/debugging-tools.md](agents/debugging-tools.md) | which tool for which problem: insider, recon, PhoenixReplay, LiveDebugger, Argus | current |
| [agents/jobs-that-run-twice.md](agents/jobs-that-run-twice.md) | retries, crashes and the key of a call | current |
| [agents/issue-tracker.md](agents/issue-tracker.md) | where the issues are and how to read and make one | current |
| [agents/triage-labels.md](agents/triage-labels.md) | the triage labels, and which are not on the tracker yet | current |
| [agents/domain.md](agents/domain.md) | how agents read the glossary and the decisions | current |

## For who builds on Commerce

| Page | Holds | Status |
|---|---|---|
| [../usage-rules.md](../usage-rules.md) | a plugin, and what one never does; shipped in the package | current |
| [../usage-rules/events.md](../usage-rules/events.md) | every question and notice, its payload, and whether it runs yet | current |
| [../usage-rules/places.md](../usage-rules/places.md), [kinds.md](../usage-rules/kinds.md), [money.md](../usage-rules/money.md), [settings.md](../usage-rules/settings.md), [testing.md](../usage-rules/testing.md) | parts of pages, kinds, amounts, settings and samples, the test kit | current |
| [plugins/README.md](plugins/README.md), [plugins/events.md](plugins/events.md) | write a plugin: a page for each kind, and the table of every name | current |

## The plan and the design

| Page | Holds | Status |
|---|---|---|
| [plan/build-order.md](plan/build-order.md) | the lanes: who owns which files, tests, done-when | lanes 1.1 to 1.3, 2.1, 2.3, 2.4, 3.1, 3.2, 3.4, 4.2, 5.1, 6.1, 8.1 and the core of payments are on `master`; the rest is to build |
| [plan/architecture.md](plan/architecture.md) | the design of every area | a plan: for a built area its guide and the code win |
| [plan/risks.md](plan/risks.md) | the ten most likely ways this ends half done or unsafe, each with its check | current |
| [adr/README.md](adr/README.md), [adr/adr-template.md](adr/adr-template.md) | the decisions, one line each, with their area; the template of a new one | current |
| [artifacts/README.md](artifacts/README.md) | illustrated guides, one folder per slug; optional reading | none yet |
| [../develop/mishka_commerce_design/README.md](../develop/mishka_commerce_design/README.md) | the design: how to open, build and check it | current |

## Handoffs

How one is written: [handoffs/README.md](handoffs/README.md).

What one task did, on its day. History: where a handoff and a guide differ, the guide is right. A new one gets its
line here, under its area.

| Area | Handoffs |
|---|---|
| the project and its skeleton | [project setup](handoffs/2026-12-21-project-setup.md), [skeleton](handoffs/2026-12-21-skeleton.md) |
| catalogue | [data](handoffs/2026-12-22-catalogue-data.md), [pages](handoffs/2026-12-22-products.md), [the edit grid put right](handoffs/2026-12-22-gridfix.md), [the product editor](handoffs/2026-12-22-product-editor.md), [collections](handoffs/2026-12-22-collections.md), [collections made fast and tight](handoffs/2026-12-23-collections-fast.md), [the counts of Products made fast](handoffs/2026-12-23-products-fast.md), [what each looks like](handoffs/2026-12-23-looks.md) |
| buyers | [data and pages](handoffs/2026-12-22-buyers.md) |
| numbers | [the totals, the Overview, the bell and the search](handoffs/2026-12-24-numbers.md) |
| extend | [the three pages and their data](handoffs/2026-12-23-extend.md) |
| custom fields and rules | [data and pages](handoffs/2026-12-24-custom-fields-and-rules.md) |
| import and export | [the runs, the lists and their form](handoffs/2026-12-24-import-export.md) |
| getting paid | [the core](handoffs/2026-12-22-getting-paid.md), [the pages put right](handoffs/2026-12-22-payfix.md) |
| discounts and segments | [data and pages](handoffs/2026-12-22-discounts-segments.md) |
| delivery | [data and pages](handoffs/2026-12-22-shipping.md), [parcels, tracking and pickup](handoffs/2026-12-24-parcels.md) |
| cart | [the cart, the checkout, paying and the thanks](handoffs/2026-12-24-cart-and-checkout.md), [the carts buyers left](handoffs/2026-12-24-left-carts.md) |
| orders | [data, placing and the flow](handoffs/2026-12-23-orders.md), [the pages](handoffs/2026-12-23-order-pages.md) |
| returns | [the way, the money and the pages](handoffs/2026-12-24-returns.md) |
| emails | [the emails and their page](handoffs/2026-12-23-emails.md) |
| storefront | [what a visitor sees, and its admin page](handoffs/2026-12-23-storefront.md), [its pages read less](handoffs/2026-12-24-storefront-speed.md) |
| stock | [data and page](handoffs/2026-12-22-stock.md) |
| store, settings, languages | [settings](handoffs/2026-12-22-settings.md) |
| tables and forms | [tables](handoffs/2026-12-22-tables.md), [forms](handoffs/2026-12-22-forms.md) |
| the shape of the shared code | [shape](handoffs/2026-12-22-shape.md) |
| test kit | [test kit and samples](handoffs/2026-12-22-test-kit.md) |
| the files for agents | [agent files](handoffs/2026-12-22-agent-files.md) |
