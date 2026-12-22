# The balance of a customer is the sum of its lines, judged under their lock

`StoreCredit` is written once a line and never changed. A spend and a line made by hand lock the customer's row,
add up the lines and refuse what would go below nothing, so two at once cannot spend the same credit. No
balance is kept on the customer: a kept number and a ledger can disagree, and then nobody knows which is true.
`balance_after_minor` on a line is for the reader of the history only.

One order spends once and one refund gives once, by a unique index each, so a job that runs twice is safe.
A line made by hand is final, and has a reason, a source and who made it; a mistake is put right by a line
the other way.
