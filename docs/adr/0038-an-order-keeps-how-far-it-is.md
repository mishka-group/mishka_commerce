# An order keeps how far it is, so a tab is one filter and one count

A store names, adds and switches steps of its own, so a tab such as "Packed" cannot ask for a step by its key. To work it out from the
flow for each row would read every order for each count.

**Each order has a `stage`**: the last of the core's five steps it reached, whatever steps of the store stand between. It is written with the step
(`Orders.Changes.Reach`), by nobody else, and an index holds it with the store.

**What a tab, a filter or a tile means is written once**, as an expression in `Orders.OrderList`. The table narrows by it and the counts count by
it, so a tab shows as many rows as it says. All of them come from one read (`Orders.Counts`), which asks as many questions for a hundred
thousand orders as for ten.

**A test order is in no tab, count or sum but its own.** A cancelled order is under All, and under Refunded when its money went back.

**On All stores nothing is added up over currencies.** Each currency has its own sum: a rate of today for the money of last month would be a
number nobody was paid.
