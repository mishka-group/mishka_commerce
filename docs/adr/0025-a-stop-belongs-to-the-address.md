# A stop belongs to the address, not to what the email was about

Anyone can type anyone's address into "tell me when it is back". So a typed address gives no consent and causes one
email to its owner, whose press on the link makes it wait. That an owner stopped is kept apart from the request in
`Store.Mailbox`, one row for a store and the hash of an address: a request goes with its variant, and an erased buyer
goes too, but nobody may write to them again.

The row is also the lock. Asking, confirming, stopping and erasing take it first, so three emails a day is three however
many ask at once, and nothing passes a stop. The key of the stop link is the row's and never changes.

It is in `store/` because the newsletter, the cart reminders (lane 5.1) and every email of lane 5.3 that is not about an
order ask it too. A customer's `Consent` says yes to something; the mailbox says no to all of it.

## Considered options

- `stopped` as a state of the request. Built first, refused: it was forgotten with the product.
- The customer's `Consent`. Refused: who asks for an email is often no customer, and it needs an account's or an order's
  proof.
