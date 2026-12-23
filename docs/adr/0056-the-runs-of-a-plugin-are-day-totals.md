# The runs of a plugin are day totals, and an error is kept by its name

A run of a plugin is a moment of a checkout, so a row for each would cost more than the run. Each node counts in memory and adds to one row
a day for each store, plugin, event and error, once a minute. A node that is killed loses a minute, which a health card can bear.

Of an error only the name of its exception is kept (`ArgumentError`). Its message may hold what a buyer typed, and this page is read by
people who may not see buyers. The whole story is in the log of the server.
