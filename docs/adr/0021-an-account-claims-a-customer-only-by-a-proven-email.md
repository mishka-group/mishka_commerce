# An account claims a customer only by an email it has proven

A checkout without an account makes a customer from what is typed (`MishkaCommerce.Buyers.enter/3`). Whoever
types an email that is a customer already gets that row for the order and is told nothing of it, and nothing
they typed overwrites it. An account takes the row only in `Buyers.open_account/2`, which reads the CMS user
again: it is of this site, and its email is confirmed. Typing an address, in a checkout or a profile, never
opens one.

So somebody who orders with another person's email puts an order in that person's list, and learns nothing.
The other way round, an answer of "this email is known here", would tell anybody who shops where.

## Considered options

- Ask a guest who types a known email to sign in. Refused: it says that the email is a customer's.
- A second row for a guest with a known email, merged later. Refused: one email is one customer of a store,
  and blocks, limits of one a buyer and credit all rest on it.
- Let the staff link an account by hand. Refused: a merge does it for two rows, and the email proves the rest.
