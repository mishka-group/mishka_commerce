Stage C2: getting paid: providers per store, test mode, tax by the provider
---
Part of #1. Needs #4. Pages: #35, #36, #37. What every page shares: #3.

## Goal
A store can take money: its own provider keys, a test mode, and tax worked out by the provider.

## Steps
- [ ] The `mishka_pay:credentials` plugin: keys per store and per slot (test, live), sealed in the store's settings.
- [ ] Payments page: providers as cards with their health; one provider as a tabs form made from the provider's own settings struct; a test payment panel.
- [ ] Tax page: the switch for the provider's tax service, prices with or without tax, registrations, the tax number of business buyers, buyers marked "no tax".
- [ ] The webhook route per store behind the extension gate, with the inbox and replay of mishka_pay.
- [ ] On Mishka Cloud: the connected account and the platform fee, shown only in Cloud mode.
- [ ] Offline ways to pay (cash on delivery, bank transfer, pay at pickup) as #21 decides.
- [ ] Events: `commerce:payments:providers`, `commerce:provider:methods`, `commerce:tax:before_calculate`, `commerce:tax:services`.

## Done when
- [ ] A store connects a sandbox account, and a test payment goes through and shows on the page (truth test against the provider's sandbox).
- [ ] The keys of one store are never used for another (test).
- [ ] A webhook with a wrong signature is refused and listed; a replay handles a missed event once.
