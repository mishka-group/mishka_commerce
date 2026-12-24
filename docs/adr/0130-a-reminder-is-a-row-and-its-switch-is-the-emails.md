# A reminder of a left cart is a row, and its switch is the email's

A store reminds buyers of a cart by a rule of its own: after how long a cart counts as left, when the first email goes, and which of the three go (#40). An Automation
workflow could do it, but Automation is a package a store may not have.

Two jobs of Commerce do it. `:leave` notes on the cart that its buyer went away, and `:remind` sends what is due. Each reminder is one row for its number on
the cart, so of two that come at once the database refuses one and nobody is written to twice.

- **The switch and the code of a reminder are those of its email** on the page Emails. The page of left carts shows the same switch, so there is one truth.
- A person may press "Remind" though the switch is off: the switch is the rule's. Consent, a stopped address and a buyer who ordered since hold for both.
- The rule counts for carts that are left from then on, and the job looks at the switch again as a reminder falls due.
- Automation hears `cart.left` and `cart.recovered` by the door every listener stands on, and may do more.
