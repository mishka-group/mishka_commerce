# A store's facts are one `StoreProfile` row; its switches are core settings

The page issues say "`StoreProfile` through `Settings.define/3`" for most of a store's choices. We
split by need: a value a query joins, an invariant protects or a counter moves atomically (currency,
time zone, state, order and document counters, legal name, goal, plan) is a column of the one
`StoreProfile` row per site; every plain switch, number and text is a core setting
`commerce.<area>.<key>` with scope `:site`, so it gets the core's sealing, defaults, API and settings
page for free.

## Consequences

"Read the store's settings" is two reads at most, both cached by the core or loaded once per page. A
switch never becomes a column without a reason written in the resource's moduledoc.
