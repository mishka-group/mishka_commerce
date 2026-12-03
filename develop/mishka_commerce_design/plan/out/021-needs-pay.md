Needs: what the payment SDK must add for a shop
---
Part of #1, a step of #4 and #6.

Payments go only through mishka_pay. It already gives the checkout, payment intents, capture, refunds, webhooks with an inbox, keys per store, the platform fee, the provider's tax service, invoices and credit notes, payouts, test mode and risk signals.

## What is asked

- [ ] **Payment not by card**: cash on delivery, bank transfer, pay at pickup, as a provider plugin, so an order can be "awaiting payment" and be marked paid by a person. (Owner question 4 of #1: here or inside Commerce.)
- [ ] **A fuller second provider**: capture, disputes and customers, so a store is not tied to one provider.
- [ ] **Wallet domain registration** for a store's own domain.
- [ ] **Store credit** is kept by Commerce, not at the provider, so it works with every provider.

## Done when
- [ ] Each need has its issue in mishka_pay (no private name in that public repo), linked here.
- [ ] #6 names what it can ship before each one lands.
