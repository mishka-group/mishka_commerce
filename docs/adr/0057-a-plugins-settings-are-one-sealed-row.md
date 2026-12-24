# What a store fills in for a plugin is one row of its own, not settings of the store

The settings of the store (`commerce.*`) are read from a cache of every node and shown in "Last changes". What a plugin asks for is a shape
only its struct knows, with secrets in it. So it is one row for each store and plugin, checked by the plugin's own struct as it is saved, its secrets
sealed, its history without the values. A row that does not fit the struct after an update reads as nothing, and the plugin must bear it.
