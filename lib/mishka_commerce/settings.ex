# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Settings do
  @moduledoc """
  Commerce's plain switches and numbers: settings of the core (`MishkaCmsCore.Settings`), named
  `commerce.<area>.<key>`, one value a store (ADR 0010).

  An area defines its own in `c:MishkaCommerce.Area.settings/0`, with the default, the limits and the
  help in one place:

      MishkaCommerce.Settings.define("commerce.orders.unpaid_days", :integer,
        default: 3, min: 1, max: 14, label: gettext_noop("Cancel an unpaid order after"))

  and every reader and form goes through here:

      MishkaCommerce.Settings.get("commerce.orders.unpaid_days", site_id)
      #=> 3
      MishkaCommerce.Settings.put(actor, "commerce.orders.unpaid_days", 5, site_id)
      #=> {:ok, 5}

  A read is a cache lookup, no query. A write is the actor's: it needs
  `admin:dashboard:commerce:settings` (or its `admin:api:` twin), except under `commerce.plugin.`,
  where a store keeps its plugins' switches and settings and which `admin:dashboard:commerce:extend`
  opens.

  A write is a row of the store's history (`MishkaCommerce.Store.SettingChange`), and is told on the `store`
  topic (`MishkaCommerce.Topics`) with the key as its id, so an open page shows it.

  They are drawn on Commerce's own Settings page, so the core's settings page does not list them.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.{Localized, Settings}
  alias MishkaCommerce.{Areas, Topics}

  @prefix "commerce."
  @writers ["admin:dashboard:commerce:settings", "admin:api:commerce:settings"]
  @plugin_writers ["admin:dashboard:commerce:extend", "admin:api:commerce:extend"]

  @doc "A setting of a store, as `MishkaCmsCore.Settings.define/3` takes it."
  @spec define(String.t(), Settings.input_type(), keyword()) :: Settings.definition()
  def define(@prefix <> _key = key, type, opts \\ []) do
    own = [
      scope: :site,
      source: :extension,
      category: "commerce",
      permission: @writers,
      visible: false
    ]

    Settings.define(key, type, Keyword.merge(own, opts))
  end

  @doc "Every definition Commerce registers: the areas' own, and who writes the rest."
  @spec definitions() :: [Settings.definition()]
  def definitions do
    [
      define(@prefix, :string, match: :prefix),
      define("commerce.plugin.", :string, match: :prefix, permission: @plugin_writers)
    ] ++ Areas.settings()
  end

  @doc """
  The definition of a plain switch or number, `nil` for a key nobody defined. It is the core's, which holds what every
  extension registered, or the area's own on a node where the core has not loaded them yet.
  """
  @spec definition(String.t()) :: Settings.definition() | nil
  def definition(@prefix <> _key = key),
    do: Settings.definition(key) || Enum.find(Areas.settings(), &(&1.key == key))

  @doc "Every definition a store has a value of, an extension's under `commerce.` too, in the order they were registered."
  @spec listed() :: [Settings.definition()]
  def listed, do: Enum.uniq_by(Settings.definitions("commerce") ++ Areas.settings(), & &1.key)

  @doc "The store's value of `key`, its default when the store never set it."
  @spec get(String.t(), String.t() | nil) :: term()
  def get(@prefix <> _key = key, site_id), do: Settings.get(key, default(key), site_id)

  @doc "The number `value` of `key` in words, with the unit of its definition: `3 days`."
  @spec amount(String.t(), integer()) :: String.t()
  def amount(@prefix <> _key = key, value) when is_integer(value) do
    case definition(key) do
      %{unit: "days"} ->
        gettext(
          ".input {$count :number}\n.match $count\none {{{$count} day}}\n* {{{$count} days}}",
          count: value
        )

      %{unit: <<_first, _rest::binary>> = unit} ->
        gettext("{$number} {$unit}", number: value, unit: Settings.text(unit))

      _no_unit ->
        Localized.number(value)
    end
  end

  @doc "Sets `key` for the store, as `actor`, cast and checked against its definition."
  @spec put(map(), String.t(), term(), String.t()) :: {:ok, term()} | {:error, term()}
  def put(actor, @prefix <> _key = key, value, site_id) when is_binary(site_id) do
    before = get(key, site_id)

    with {:ok, checked} <- checked(key, value),
         {:ok, saved} <-
           Settings.put_as(actor, key, checked,
             site_id: site_id,
             source: :extension,
             category: "commerce"
           ) do
      remember(actor, key, {before, saved}, site_id)
      Topics.tell("store", :changed, key, site_id)
      {:ok, saved}
    end
  end

  defp remember(_actor, "commerce.plugin." <> _own, _values, _site_id), do: :ok

  defp remember(actor, key, values, site_id) do
    scope = [actor: actor, tenant: site_id, authorize?: false]

    key
    |> definition()
    |> changes(values)
    |> Enum.each(&MishkaCommerce.record_setting_change!(Map.put(&1, :key, key), scope))
  end

  defp changes(%{type: :list}, {before, saved})
       when is_list(before) and is_list(saved) do
    Enum.map(saved -- before, &%{item: &1, change: :added}) ++
      Enum.map(before -- saved, &%{item: &1, change: :removed})
  end

  defp changes(%{type: type}, {_before, saved}) when type in [:boolean, :integer, :select],
    do: [%{value: to_string(saved)}]

  defp changes(_typed, _values), do: [%{}]

  # What a plugin keeps under its own name was cast by the plugin's own struct.
  defp checked("commerce.plugin." <> _key, value), do: {:ok, value}

  defp checked(key, value) do
    with %{} = definition <- definition(key),
         :error <- Settings.cast(definition, value) do
      {:error, :invalid_value}
    else
      nil -> {:error, :unknown_setting}
      cast -> cast
    end
  end

  defp default(key) do
    case definition(key) do
      nil -> nil
      %{default: default} -> default
    end
  end
end
