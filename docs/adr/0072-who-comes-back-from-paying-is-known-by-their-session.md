# Who comes back from paying is known by their session

A provider sends the buyer back to an address of ours, often before its own message is there. An id of the order or of the payment in that address would show the order to
whoever has it: in a log, in a history, in a message to a friend.

There is none. `GET /commerce/checkout/return` looks at the last try of this very browser's or account's cart, asks the provider once, has the order written (ADR 0007),
and leads to the page of the thanks. That page finds the last order of who looks in the same way. While the payment is not told yet it says so, asks a few times
more and goes on by itself. Another browser reads that all about an order is in its email, and nothing else.

What follows: a buyer who pays in one browser and is sent back to another, as an app of a bank may do, sees no order there. The email has it.
