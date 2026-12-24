# The carts buyers left

To work here, start with [the guide of the area](../agents/carts.md), "A cart that is left".

## Unfinished

- **"Make it an order"** of the page One cart (#41) is not there. It is the New order of the page Orders (#26), whose only link so far has the email of
  the buyer in its address.
- **Device, where they came from and the minutes on the site** are not kept by a cart, so neither page shows them.
- **A cart that is deleted** is gone at once, with no Undo: its email goes with it.
- **The export** of one cart and the words an assistant would write for its reminder.

## Done

- **A cart counts as left** after the minutes the store sets, with its worth and the name of the buyer as they were then.
- **Up to three reminders**, each an email with a switch and words of its own, and by hand at most two. Only who said yes to news gets one, and
  that is asked again as it leaves ([0130](../adr/0130-a-reminder-is-a-row-and-its-switch-is-the-emails.md)).
- **The link** of a reminder puts a copy of the goods in the cart of whoever opens it, on any device
  ([0131](../adr/0131-the-link-of-a-reminder-gives-a-copy-of-the-goods.md)).
- **What came back** as an order is counted once, on the cart it began with.
- **Two pages**: Abandoned carts and One cart, with the places `commerce:carts:recovery`, `commerce:cart:actions` and `commerce:cart:side`.
- **A page of the shop that lacks its button** is said on Storefront, on the Overview and in the installer's check, and ours is offered as a draft beside it.
