# guarded_struct: how Mishka Commerce shapes data

Every struct and every map-shaped value in this repo is a guarded_struct, inside an Ash resource or
outside it. Never write `defstruct`, a hand-made `new/1`, or several small modules for one shape.
Read this page before you declare data; read the package's own rules before you use a feature.

The pattern to follow is Mishka Automation's (owner, 2026-12-22): one nested shape, made through `builder/1`, in place of
several small struct modules. When you touch a shape that is still several files, make it one and delete the rest.

## Decide where a shape belongs

Take the first line that fits.

| The shape or the rule | Goes in | In Commerce |
|---|---|---|
| A fixed map of a resource: we know its keys | the resource's own `guardedstruct`, `auto_wire true`, a `sub_field` for the map | `facts` of `Buyers.CustomerEvent`: a key nobody declared is refused |
| A shape a plugin brings | the plugin's own settings module, which the plugin names | `kind_data` of a product and a variant: `editor_section/1` of the kind gives the module, `Catalogue.Kinds.cast/4` runs its `builder/1` |
| A shape an admin makes | a schema as data, below | `custom` of a product and a customer, with the custom fields (#56) |
| A rule that only checks or cleans one field | `derives:` on the field, or a `validator:` that is a function beside the data it knows | the names and notes of `Stock.Batch`; `Helpers.Currencies.valid/2` and `Countries.valid/2` |
| A map whose keys others choose | `dynamic_field` with a `validator:` that bounds it | `filters` and `sort` of `Store.SavedView`, both through `choice/2` |
| A rule over fields always sent together | `main_validator` of the shape | none yet |
| A rule that reads the database, or a value the change did not send | an Ash validation | `Catalogue.Validations.Free` asks who holds a variant; `CompareAt` needs the price of the row when only the price before is saved |

`test/mishka_commerce/code_design_test.exs` fails for a map of a resource with no shape. The few left are named there, each with
its reason.

These stay several modules on purpose: `Plugin.ProductKind.{Line,Part,Buyer,Sold}`, since a callback takes each alone (a
`Sold` is asked about before there is an order, a `Buyer` comes with no line in an erase), and the plugin contracts, which
share the fragment `Plugin.Base` and differ in their callbacks.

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
- **One shape to the bottom.** What a page edits whole is one shape, its lists and parts nested in it, and the rules
  between the parts (ids that are unique, a line that points at something there) are its `main_validator`: not checks in a
  page or a job.
- **A page shows its errors.** `{:error, [%{field:, message:}]}` goes to the field, as
  `MishkaCommerceWeb.FieldTypes.StructFields` does; the page has no rules of its own.
- **What is stored was built.** Read a stored map back through the same `builder/1`, and prove it with a round trip: build,
  store, load, build again, equal.

## A shape an admin makes: a schema as data

Custom fields and record types (#56) are made in the admin, so no compiled module can hold them. Nothing of this is built
in Commerce yet; it is how it is to be built.

- **The schema is a guarded_struct itself**: a list of field descriptions (name, type, required, default, label, help,
  options, and nested fields for a group or a list). What an admin saves goes through its `builder/1`: names are unique,
  types come from a fixed list.
- **The rules an admin picks are numbers and choices** (`min`, `max`, `format`, `options`). Our code turns them into the
  `derives` string. A derive string is code: its operands are evaluated, so no text of an admin ever becomes part of one.
- **Values are checked at runtime** by walking the schema: each field with `GuardedStruct.Validate.run/2`, groups and lists
  recursively, errors in guarded_struct's shape.
- **The slot in a compiled shape** is a `dynamic_field`, whose keys stay as given, beside the version of the schema it follows.
- **Never** `Code.eval_*`, `Module.create` or an atom from what an admin typed. Names stay strings.
- **One component draws any schema** as a form, so a new shape needs no new code.
- The `url` op asks DNS: check an address in your own code where a save must not wait for the network.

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
attribute that holds a nested shape points at a standalone guarded module (`struct:`) when a form or the API reads the
same shape; a map only the resource knows is a `sub_field` in place. `lib/mishka_commerce/stock/batch.ex` is a small one
to copy.

Traps, each in `guarded_struct/usage-rules/ash.md`:

- **Declare the attribute too.** The extension cleans and checks; the resource still owns `attributes`.
- **Ash casts first.** `validate(string)` on a `:string` attribute and `each=[string]` on a typed list never see a wrong type:
  write what Ash cannot say (`max_len`, `each=[slug]`).
- **An `expr(...)` on a field of the shape makes the action not atomic.** Keep a counter out of the `guardedstruct`.
- **A nested map is stored with its defaults**, so a change that sends part of a `sub_field` writes the rest as `default:` or
  `nil`: send the map whole.
- **The error of a nested field** has the names it sits in as its `path`; one of a list names the list, not the item.

- **A `validator:` runs before the `derives:`** and gets the value as it was typed: it cleans what it compares and answers
  the clean value (`Countries.valid/2`). It runs only when the field is in the changeset; nil is left to the attribute.
- **A declared field that was not sent is stored as nil** in a `sub_field`. A reader asks `is_binary/1`, not whether the key
  is there.
- **A field that is not `filterable?`** can be in no Ash filter, the system's own neither (`Store.Validations.NoAmounts`).

## Rules

1. Sanitize, then validate, in `derives:`; never in the caller, a LiveView or a controller.
2. Nest with `sub_field` / `structs: true` / `conditional_field`; split into its own module only
   when another shape reuses it, then point at it with `struct:` / `structs:`.
3. Every input from outside (webhook, import, API) passes `authorized_fields: true` and
   `dynamic_field` for its free-form part.
4. Errors stay in guarded_struct's shape (`{:error, [error_map]}`); show them with their `field`.
5. A rule needed twice becomes a derive extension, not a copied `validator:` or a second Ash validation.
6. `Module.builder/1` is the only way to make the struct; never `%Module{}` with raw input.
7. The one `defstruct` of this repo is `MishkaCommerce.Helpers.Secret`: a wrapper that must not print or travel, with no
   rules. It is no model for data.
