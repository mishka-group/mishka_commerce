# Buyer data stays out of the event log, so an erase has nothing to chase

The extension's log is AshEvents (#1), and an AshEvents log keeps the values of every change. An
erase must remove a buyer's name, email and addresses for good (#12). So the resources that hold
personal data (`Customer`, `Address`, `Cart`, `Consent`, `CustomerNote`, `BackInStockRequest`,
`PrivacyRequest`) are not tracked by the event log. A customer's story in Activity comes from
`CustomerEvent` rows through an `activity:sources` source: who did what and when, never a value.

## Consequences

Orders are in the log; their buyer fields are marked so the log does not keep them (the builder
checks how AshEvents leaves attributes out, and if it cannot, the order's buyer fields move to a
resource outside the log).
