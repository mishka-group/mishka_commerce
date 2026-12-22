# Settings and samples

## A switch or a number of the store

```elixir
defmodule MyShop.Settings do
  @moduledoc "The shop's own rule, drawn with Commerce's in \"Rules of the store\"."

  use MishkaInstaller.Event.Hook, event: "settings:register", initial: %{priority: 60}
  use Gettext, backend: MishkaCmsCore.Gettext

  @impl true
  def call(%{definitions: definitions} = data) do
    gift_wrap =
      MishkaCommerce.Settings.define("commerce.my_shop.gift_wrap", :boolean,
        default: false,
        group: "orders",
        label: gettext_noop("Offer gift wrapping"),
        description: gettext_noop("A buyer can ask for it in the cart.")
      )

    {:reply, %{data | definitions: definitions ++ [gift_wrap]}}
  end
end
```

- The key begins with `commerce.` and then your package's name. Its type is `:boolean`, `:integer`, or another of
  `MishkaCmsCore.Settings.define/3`; an `:integer` takes `min:`, `max:` and `unit:`.
- `group:` is `"orders"`, `"stock"` or `"buyers"`: the card "Rules of the store" draws it. Without one it is kept and nobody
  sees it.
- Who may write it is `admin:dashboard:commerce:settings`; say `permission:` for another.
- Read it with `MishkaCommerce.Settings.get(key, site_id)`: a lookup in a cache, no query. Write it with
  `MishkaCommerce.Settings.put(actor, key, value, site_id)`, which checks the person and the limits and adds a line to the
  store's "Last changes".

A setting is known to the whole node, so its test is not async:

```elixir
defmodule MyShop.SettingsTest do
  # Not async: what a setting is, is known to the whole node.
  use MishkaCommerce.Test.Case, async: false

  alias MishkaCommerce.{Settings, Test}

  setup do
    kept = :persistent_term.get({MishkaCmsCore.Settings, :definitions}, {%{}, [], []})
    on_exit(fn -> :persistent_term.put({MishkaCmsCore.Settings, :definitions}, kept) end)
    :ok = Test.plug_in(MyShop.Settings)
    MishkaCmsCore.Settings.load_definitions()
    :ok
  end

  test "each store has its own answer" do
    kiln = world() |> store(:kiln) |> setting("commerce.my_shop.gift_wrap", true)
    assert Settings.get("commerce.my_shop.gift_wrap", site_id(kiln))

    matcha = store(kiln, :matcha)
    refute Settings.get("commerce.my_shop.gift_wrap", site_id(matcha))
  end
end
```

## A card on the Settings page

It is a part at `commerce:settings:sections`: [places.md](places.md).

## Sample rows

The three sample stores of Commerce are filled by its own areas from the design's data
(`c:MishkaCommerce.Area.samples/0`); a package cannot add to that list. Fill your own rows with a hook on the CMS's
`installer:seed`, as `MishkaCommerce.Hooks.Seed` does: answer only your own `key`, make only what is missing, and make nothing
in a production build (`MishkaCmsCore.Install.Seeds.production_build?/0`).
