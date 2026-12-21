# The order flow is rows a store and a plugin add to, not a state machine

A store renames, reorders and adds steps, and a plugin adds its own (#28), so the steps cannot be a
fixed table of states in code. `FlowStep` rows hold the flow; `Order.step_key` points at one; the
move action checks the move against the store's rows, asks `commerce:order:before_step` and writes an
`OrderEvent`. Payment state is a separate, fixed attribute. Records whose states are fixed (a cart, a
batch, a refund, a shipment, a return, a privacy request, an import run) use AshStateMachine.

## Consequences

"Delivered", "to ship" and the lanes are read from a step's `lane` and kind, never from a step's
name, since a store may rename it.
