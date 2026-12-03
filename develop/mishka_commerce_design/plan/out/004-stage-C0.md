Stage C0: the skeleton: an empty but real extension, and every need of the CMS, gervaz, the payment SDK and Automation filed where it belongs
---
Part of #1. Needs nothing. What every page shares: #3.

## Goal
An empty but real extension inside a Mishka CMS site, and every gap of the CMS, gervaz, the payment SDK and Automation filed where it belongs.

## Steps
- [ ] Make the extension with the Igniter tasks, shaped like the File seller: the Ash domain `MishkaCommerce` with `MishkaGervaz.Domain`, `application.ex` with `plugins/0` grouped by event, the repo, `Provision`, `Permissions`, `Events`, `PluginRun`.
- [ ] One policy fragment per permission area that gives a resource its policies and its store (`site_id`, `:master_read`); the tenant test, the authorizer task and the schema test from the first resource on.
- [ ] Plugins: `installer:extension:install`, `installer:seed` (parts `pages` and `samples`, samples never in a production build), `sidebar:menus` with the menu of #3 (two levels, counts), `settings:register`, `topbar:search`, `topbar:needs`, `sidebar:status`, `doctor:checks`, `activity:sources`, `dashboard:widgets`.
- [ ] Permissions `admin:dashboard:commerce:<area>` for catalogue, stock, order, refund, delivery, return, customer, discount, payment, payout, storefront, settings, extend, developer, store, plan, erase.
- [ ] An empty Overview page and the Settings page with its first section; other parts arrive with their stages.
- [ ] The event log (AshEvents) for the extension, so every tracked resource shows in Activity with no wiring in the core.
- [ ] File the needs: #19, #20, #21, #22, each as issues in the repo they belong to, linked back here.
- [ ] Before the first line of code (not now, when coding starts): bring the whole agent structure and rules of the Mishka Automation repo here and fit them to Commerce: `AGENTS.md`, `FRICTION.md`, the glossary, the rule files, the skills (`mishka-code-design`) and `usage-rules.md`.
- [ ] Licence, when coding starts: Apache-2.0 with REUSE. `LICENSES/Apache-2.0.txt`, `REUSE.toml`, an SPDX line in every file, `reuse lint` in CI.
- [ ] CI by the shared Mishka workflow. The package starts at version 0.0.1.

## Done when
- [ ] The host compiles with the extension; the menu entry Commerce shows for a master and for a store admin and opens an empty Overview.
- [ ] A resource made in one store cannot be read from another; a master reads both through All stores (tenant test).
- [ ] Each need has its own issue where it belongs, linked here, with an owner decision where one is needed.
