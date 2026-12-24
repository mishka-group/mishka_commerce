# The link of a reminder gives a copy of the goods

The link in a reminder has to bring the cart back on any device (#40). Whoever holds the link opens it: a scanner of mail, a friend it was forwarded to, or the
buyer on their phone.

The link puts the goods and the code into the cart of whoever opens it, and moves nothing away from the cart that was left. It never brings what the buyer
typed: no name, email or address. When the cart is theirs already, nothing is copied.

- The copy names the cart it came from (`from_cart_id`), so its order counts the left one as won back. The copy is never left itself, or one buyer would be reminded twice.
- The link is over when the cart is an order, and lives as long as the cart, 30 days.
- Handing over the cart itself was refused: a scanner would take it from the buyer, and a forwarded email would show an address.
