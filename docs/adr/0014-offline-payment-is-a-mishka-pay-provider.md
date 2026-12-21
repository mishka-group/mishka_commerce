# Payment not by card is a provider plugin of mishka_pay

Status: decided by default, owner may change (question 3 of #1).

Cash on delivery, bank transfer and pay at pickup are built as a provider plugin in mishka_pay, not
inside Commerce. Every Mishka package that takes payments then gets them, Commerce keeps one way to
be paid (a provider, a checkout, a payment row), and an order "awaiting payment" is an ordinary
payment state that a person with the payment permission settles.

## Consequences

Until that provider is released, Commerce lists no offline way. mishka_pay must allow a provider that
needs no secret key.
