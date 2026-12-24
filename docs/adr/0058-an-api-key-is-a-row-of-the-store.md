# An API key is a row of the store with rights of its own, and no user

The core's keys belong to a person and carry that person's permissions: a key for a till would be the owner's whole power, and would die with the
account. A key of a store opens only what was ticked (`orders:read`), keeps its SHA-256 alone and is random enough that a fast hash is right.
Who may do more than the maker of the key may is not a question, since the maker must hold the permission `developer`. The API of lane 8.4
asks `MishkaCommerce.Extend.Keys.open/1`; until it answers, no page gives an address.
