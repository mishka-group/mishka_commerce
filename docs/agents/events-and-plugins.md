# Events and plugins: for an agent who fires one or adds a kind

How Commerce asks and tells plugins, and how a new event, place or kind is added. What a plugin's author reads is
[../../usage-rules.md](../../usage-rules.md): the payload of every event is in [../../usage-rules/events.md](../../usage-rules/events.md)
and nowhere else. Decisions: ADR 0001, 0009, 0013, 0016. Current.

| Module | Its part |
|---|---|
| `MishkaCommerce.Events` | every name, once, and which keys of a question a plugin may change |
| `MishkaCommerce.PluginRun` | `ask/4` and `tell/3`, the only way a `commerce:*` event runs. Its moduledoc is the contract |
| `MishkaCommerce.Plugins` | which plugins run, and which a store has on |
| `MishkaCommerce.Plugin`, `plugin/` | how a kind is built, and the kinds |
| `MishkaCommerceWeb.Slots` | draws the parts of a place, for who may see them |

## Ask and tell

- **Ask before the transaction opens**, in `before_transaction`: the plugins run on a connection of their own and see
  nothing uncommitted. **Tell after commit.**
- Give the payload the record and never a secret, a buyer's text or an address. `site_id` is added for you.
- What comes back is another package's input: check it as you check a form's.
- **Do not copy a change that asks or tells.** Seven places have one each today: `catalogue/__changes/ask_first.ex`,
  `stock/__changes/ask_move.ex`, `store/__changes/ask_store.ex` and `buyers/merge.ex` ask; `catalogue/__changes/tell.ex`,
  `store/__changes/tell_store.ex` and `stock/__notifiers/tell.ex` tell. They are being merged into one shared change for asking and
  one for telling, in `lib/mishka_commerce/resources/__changes/`. When those are there, use them. Until then call `PluginRun`
  from the change of your own action and say so in your handoff.

## A new event is done when

1. its name is one line in its block of `MishkaCommerce.Events`, with the keys a plugin may change;
2. it is fired through `PluginRun`, and a test asserts it (`assert_told/3`, or `answer/3` and `assert_refused/2`);
3. its row in `usage-rules/events.md` says "now", with its payload. `agent_files_test.exs` fails until it does.

## A new kind is done when

1. it is a contract as the example of `MishkaCommerce.Plugin`'s moduledoc, on a list of `Events`;
2. one module of the area asks it, turns a failure into a refusal, and reads `Plugins.all/2`;
3. its case is in `lib/mishka_commerce/test/`, built on `Test.PluginCase`;
4. `usage-rules/` has a small working example of it, whose test is that case.

## A new place

One line in `@places`, and `Slots.place/1` or `Slots.actions/1` where it is drawn. A place with no part draws nothing. Its row
in `usage-rules/places.md` says "now".

## Traps already met

- `Hook.call/3` of the installer answers the input unchanged when a plugin raises: never call it here
  (`safe_failures_test.exs`).
- A plugin's exception holds its payload. Log with `MishkaCommerce.Failure`.
- A test that plugs in a plugin Commerce ships must leave it on for the other stores: `Test.plug_in/2` does.
