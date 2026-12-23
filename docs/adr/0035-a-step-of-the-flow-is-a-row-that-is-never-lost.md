# A step of the order flow is a row that is never lost

The steps of a store are rows (`Orders.FlowStep`), not a list in a setting, since an order stands on one. An order has the id of its step
as a foreign key, so the database refuses to lose it, and a copy of its key, which says what it was.

**A step that is taken out stays a row**, with its place, and can be brought back. Orders that stand on it go on to the next step that is
on. The same is true of a plugin's step while the plugin is off.

**Placed, Paid, Packed, Shipped and Delivered are fixed**: money, parcels and emails hang on them. A store renames them, and puts steps of
its own after Paid and before Delivered.

**A person moves an order one step at a time.** Money and couriers may bring it further, since what they say is true already. The first money
brings it to Paid without asking a plugin, for the same reason.

**"Who does it" is a word on the step, not a permission.** Moving any order needs `order_move`, whatever the step. It is apart from reading
an order, from making one by hand (`order_place`, which can spend a customer's store credit) and from ending one (`order_cancel`), so
who packs can do no more than that. A store that wants one team to
do one step says so with a plugin on `commerce:order:before_step`.
