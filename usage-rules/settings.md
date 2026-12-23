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

## The settings of your own plugin

What only your plugin reads needs no key of its own: name a guarded_struct, and a store fills it in on your plugin's page.

```elixir
defmodule MyShop.Rewards do
  @moduledoc "Gives a buyer points once an order is paid, as many as the store said."

  use MishkaCommerce.Plugin.Notice,
    on: MishkaCommerce.Events.order_paid(),
    key: "my_shop.rewards",
    label: "Rewards",
    summary: "Gives a buyer points for each order.",
    maker: "My Shop",
    mark: %{icon: "gift", colour: "#fdf3dc", ink: "#8a5a00"},
    settings: MyShop.Rewards.Settings

  alias MishkaCommerce.Plugins

  defmodule Settings do
    @moduledoc "What a store fills in."
    use GuardedStruct

    guardedstruct do
      field :rate, integer(),
        default: 5,
        derives: "validate(integer, min_len=1, max_len=50)",
        hint: "Points for each order"

      field :api_token, String.t(), derives: "validate(string, max_len=100)"
    end

    @doc "What is kept sealed."
    @spec secrets() :: [atom()]
    def secrets, do: [:api_token]
  end

  @impl true
  def heard(_payload, site_id) do
    %Settings{rate: _rate} = Plugins.settings(__MODULE__, site_id)
    :ok
  end
end
```

Its test:

```elixir
defmodule MyShop.RewardsTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCommerce.{Plugins, Test}

  test "each store fills in its own" do
    kiln = world() |> store(:kiln) |> plug_in(MyShop.Rewards) |> person(:owner)
    values = %{"rate" => 9}

    assert_ok(
      act(
        kiln,
        "saves",
        &MishkaCommerce.keep_plugin_settings(%{plugin: "my_shop.rewards", values: values}, as(&1))
      )
    )

    assert %{rate: 9} = Plugins.settings(MyShop.Rewards, site_id(kiln))
    assert %{rate: 5} = Plugins.settings(MyShop.Rewards, Test.store().site.id)
  end
end
```

- The form is made of the struct: a boolean is a switch, a number a number, and `hint:` is the label. What does not fit is
  refused, whoever sends it.
- **A secret is named in `secrets/0`.** One whose name has the word `key`, `token`, `secret` or `password` in it is one even when you
  forget, and `not_secret/0` names what only sounds like one. It is kept sealed, a page shows only that
  it is there, and only `Plugins.settings/2` opens it. Never log what that answers.
- `mark` is what the plugin is drawn with on Extend: `image:`, a path the site serves, comes before `icon:` with its
  `colour:` and `ink:`. `maker:` says who made it.
- A plugin of several modules says `settings`, `mark` and `maker` once, in the module whose `key` is the plugin's; the others name it
  with `plugin:`. They have one switch, and `Plugins.settings/2` takes any of them.
- `always_on: true` is for a plugin another part of the shop stands on: no store may turn it off.
