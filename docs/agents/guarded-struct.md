# guarded_struct: how Mishka Commerce shapes data

Every struct and every map-shaped value in this repo is a guarded_struct, inside an Ash resource or
outside it. Never write `defstruct`, a hand-made `new/1`, or several small modules for one shape.
Read this page before you declare data; read the package's own rules before you use a feature.

## Where the truth is

- The package's usage rules: `deps/guarded_struct/usage-rules.md` and `usage-rules/*.md` (local
  checkout: `guarded_struct/usage-rules/` in the `__extensions/` folder of the CMS checkout). One file per topic: `dsl`, `derive`, `conditional`,
  `core-keys`, `validators`, `ash`, `api`, `errors`, `extensions`.
- The runnable walkthrough: `guarded_struct/guidance/guarded-struct.livemd` in the same checkout.
- Docs: https://hexdocs.pm/guarded_struct. Search: `mix usage_rules.search_docs <q> -p guarded_struct`.
- Mishka code that uses it: `mishka_cms_core/lib/mishka_cms_core/runtime/resources/page.ex` (in a
  resource, `auto_wire true`), `mishka_cms_core/lib/mishka_cms_core/sidebar.ex` and
  `ui_kit/contract.ex` (standalone).

## Pick the feature from the shape

| The data | Use | Not |
|---|---|---|
| A flat record with rules | `field` with `derives:` | `defstruct` + a `validate/1` |
| A record inside a record | `sub_field :x, struct() do … end` | a second module by hand |
| A list of records | `sub_field :xs, list(struct()), structs: true do … end` | `Enum.map` over a hand-made `new/1` |
| A shape already defined elsewhere | `field :x, struct(), struct: Mod` / `structs: Mod` | copying its fields |
| One key, several possible shapes (a rate's settings by its kind) | `conditional_field` with a `validator:` per child, `hint:` on each | `case` on a type key |
| Input that must not reach the struct (a confirmation) | `virtual_field` + `main_validator` | dropping it by hand later |
| Free-form, attacker-controlled maps (webhook payload, metadata) | `dynamic_field` (keys never become atoms) | `field :x, :map` |
| A value set by the system (id, slug, timestamps) | `auto: {Mod, :fun}` | setting it in the caller |
| A value copied from elsewhere in the input (site, actor) | `from: "root::site_id"` | copying it in the caller |
| A field allowed only with another one | `on: "path"`, or `domain: "!role=String[admin]"` to compare | an `if` in a validator |
| Unknown keys must be refused | `authorized_fields: true` on the section or the `sub_field` | `Map.take` |
| Rules across fields | `main_validator: {Mod, :fun}` | a check after `builder/1` |
| A rule used in many places | a derive extension (`use GuardedStruct.Derive.Extension`) | a copied validator |
| A map attribute of an Ash resource | `extensions: [GuardedStruct.AshResource]`, `guardedstruct do auto_wire true … end` | a custom Ash change |

## One shape, nested: not four modules

A shipping rate as data: its delivery time, its countries and its settings, whose shape depends on the
kind of rate. The names are an example, not the resources of stage C6:

```elixir
defmodule MishkaCommerce.Example.Rate do
  use GuardedStruct

  guardedstruct authorized_fields: true do
    field :id, String.t(), auto: {Ecto.UUID, :generate}
    field :site_id, String.t(), from: "root::site_id", enforce: true

    field :kind, String.t(),
      enforce: true,
      derives: "sanitize(trim, downcase) validate(enum=String[flat::by_weight])"

    field :name, String.t(), derives: "sanitize(trim, squish) validate(string, not_empty, max_len=120)"

    sub_field :days, struct(), authorized_fields: true do
      field :from, integer(), default: 1, derives: "validate(integer, min_len=0, max_len=60)"
      field :to, integer(), default: 3, derives: "validate(integer, min_len=0, max_len=60)"
    end

    sub_field :places, list(struct()), structs: true do
      field :country, String.t(), enforce: true, derives: "validate(string, not_empty)"
    end

    conditional_field :settings, any(), priority: true do
      field :settings, struct(), struct: MishkaCommerce.Example.Flat,
        validator: {MishkaCommerce.Example.Checks, :flat}, hint: "flat"

      field :settings, struct(), struct: MishkaCommerce.Example.ByWeight,
        validator: {MishkaCommerce.Example.Checks, :by_weight}, hint: "by_weight"
    end

    dynamic_field :metadata
  end
end
```

`builder/1` returns `{:ok, %Rate{days: %Rate.Days{}, places: [%Rate.Places{}], …}}` or
`{:error, [%{field:, action:, message:}]}`. The submodules (`Rate.Days`, `Rate.Places`) are generated;
their types are linked in `t()`. Check every op above against `guarded_struct/usage-rules/derive.md` before copying:
the example shows the shape, not a tested contract.

- **One way in.** A page, an import, the API and a test all make a value through the same `builder/1`,
  so the same rules and the same errors apply everywhere.
- **A plugin brings its own settings module.** A kind that a plugin adds at runtime cannot be a
  `conditional_field` (its list is fixed at compile time): build its settings with the module the
  kind names. The same module makes the settings form on One provider (#36) and One plugin (#59).
- **A shape an admin makes** (custom fields and record types, #56) is data checked at runtime with
  `GuardedStruct.Validate.run/2`, never a compiled module: no `Code.eval_*`, no `Module.create`, no atom
  from admin input, and the ops come from a list the form offers.

## A main_validator sees the input, not the struct

Found in a sibling extension (guarded_struct 0.1.11, `runtime.ex` `build_prepared/2`):

- It runs **before** the fields' `derives`, on the values as given: a `type` of `" STRING "` is not
  trimmed or downcased yet. Clean what you compare inside the validator.
- It gets **only the keys the input has**: a missing key is not there with its default. Read with
  `Map.get(attrs, key)`, never `%{attrs | key: …}` or a pattern on the key.
- It does **not** get `sub_field` or `structs:` data, and a `sub_field` with `default: %{}` is
  built only when the key was sent; when it is missing the struct holds the raw `%{}`. So a part
  that must always be built is a plain `map()` field the main validator builds with its own
  module.
- When a rule needs the built children
  (unique names across a list), make the slot a plain `list()` field and build each item in the
  main validator with the child module's `builder/1`.
- Inside an Ash resource's `guardedstruct` every nested builder returns a **plain map**, the
  `struct:` module's own included, and so does any builder its main validator calls. Match on
  maps, never on the struct, in code a shape's rules run, so the shape works in a resource and on
  its own.
- Declare a field's type as a type, `String.t()` or `boolean()`, not `:string`: the second argument
  is the typespec, and `:string` makes it the atom, which Dialyzer then reports.

## Inside an Ash resource

```elixir
use Ash.Resource, domain: MishkaCommerce, extensions: [GuardedStruct.AshResource]

guardedstruct do
  auto_wire true
  field :name, :string, derives: "sanitize(trim) validate(string, not_empty, max_len=200)"
end
```

`auto_wire true` adds `GuardedStruct.AshResource.Change`; plain values keep update actions atomic.
Write `derives:` on the field (the `@derives` decorator is for `use GuardedStruct` only). A map
attribute that holds a nested shape points at a standalone guarded module (`struct:`), so one
declaration serves the resource, its form and the API's input.

## Rules

1. Sanitize, then validate, in `derives:`; never in the caller, a LiveView or a controller.
2. Nest with `sub_field` / `structs: true` / `conditional_field`; split into its own module only
   when another shape reuses it, then point at it with `struct:` / `structs:`.
3. Every input from outside (webhook, import, API) passes `authorized_fields: true` and
   `dynamic_field` for its free-form part.
4. Errors stay in guarded_struct's shape (`{:error, [error_map]}`); show them with their `field`.
5. A rule needed twice becomes a derive extension, not a copied `validator:`.
6. `Module.builder/1` is the only way to make the struct; never `%Module{}` with raw input.
