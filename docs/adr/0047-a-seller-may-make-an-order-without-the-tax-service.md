# A seller may make an order while the tax service does not answer

A store that hands its tax to a provider asks it for each bill. When the provider refuses or cannot be reached, a checkout stops: no buyer is
charged a tax that was guessed. For an order a seller makes or changes by hand that was a dead end, and in a store whose provider still has
test keys no order could be made at all.

**Commerce has no rate of its own to fall back on.** It stores no table of rates, on purpose. So nothing is worked out in its place.

**The seller chooses, and the order says so for ever.** The form asks what happens to the tax: the service works it out, or the order is made
without tax (`tax.left_out` in the snapshot, "Your team made this order without tax." in its history). A changed order may instead keep the
tax it had. It is never chosen by itself: the first answer is always the service, and its refusal names the provider, what it said, what is
missing, the other choice, and where the connection is repaired.

**An order made without tax stays without.** Changing it does not ask the service, since a tax that shows up in a second bill is one the buyer
never agreed to.

An order changed with the tax it had keeps the reference the service gave for the first bill, so the service's own report holds that amount.
