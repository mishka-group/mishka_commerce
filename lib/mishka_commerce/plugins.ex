# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugins do
  @moduledoc """
  Which plugins run, and which of them a store has on.

  One runs for the whole install while mishka_installer has it started. On top of that each
  store has a switch of its own, the setting `commerce.plugin.<key>.on` (ADR 0009), whose default is
  the plugin's `on_by_default`. `all/2` lists a kind for one store, both applied:

      MishkaCommerce.Plugins.all(MishkaCommerce.Plugin.Rate, site_id)
      #=> [MishkaCommerce.Delivery.FlatRate, MyShop.ZoneRate]

  It reads the event's compiled module and the settings cache, so it costs no query and no plugin is
  called. A module on the event that does not use the kind's contract is left out, and when two have
  one key the first one wins.
  """

  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Topics
  alias MishkaInstaller.Event.ModuleStateCompiler

  @typedoc "A plugin kind: a contract module with an `event/0` (`MishkaCommerce.Plugin`)."
  @type kind :: module()

  @doc "Every plugin of `kind` that runs and is on for `site_id`, in their order."
  @spec all(kind(), String.t() | nil) :: [module()]
  def all(kind, site_id), do: kind |> installed() |> Enum.filter(&on?(&1, site_id))

  @doc "Every plugin of `kind` that runs, whatever a store's switch says."
  @spec installed(kind()) :: [module()]
  def installed(kind) do
    kind.event()
    |> running()
    |> Enum.filter(&of_kind?(&1, kind))
    |> Enum.uniq_by(& &1.__contract_values__().key)
  end

  @doc "Finds a plugin of `kind` by its `key`, when it runs and is on for `site_id`."
  @spec fetch(kind(), String.t(), String.t() | nil) :: {:ok, module()} | :error
  def fetch(kind, key, site_id) do
    case Enum.find(all(kind, site_id), &(&1.__contract_values__().key == key)) do
      nil -> :error
      module -> {:ok, module}
    end
  end

  @doc "What each plugin of `all/2` declares, its words in the reader's language."
  @spec infos(kind(), String.t() | nil) :: [struct()]
  def infos(kind, site_id), do: kind |> all(site_id) |> Enum.map(& &1.info())

  @doc """
  Whether the store has the plugin on. Takes a plugin module or a plugin's key; a module that is not
  a plugin of Commerce (another package's own hook) has no switch and is on.
  """
  @spec on?(module() | String.t(), String.t() | nil) :: boolean()
  def on?(key, site_id) when is_binary(key), do: switched?(key, true, site_id)

  def on?(module, site_id) when is_atom(module) do
    case contract?(module) do
      true ->
        switched?(plugin_key(module), module.__contract_values__().on_by_default, site_id)

      false ->
        true
    end
  end

  @doc """
  Turns the plugin `key` on or off for the store, as `actor`, who needs
  `admin:dashboard:commerce:extend`. The pages that show its parts hear it on the `plugins` topic.
  """
  @spec switch(map(), String.t(), boolean(), String.t()) :: {:ok, boolean()} | {:error, term()}
  def switch(actor, key, on?, site_id) when is_boolean(on?) do
    with {:ok, _value} <-
           Settings.put_as(actor, switch_key(key), on?,
             site_id: site_id,
             source: :extension,
             category: "commerce"
           ) do
      Topics.tell("plugins", :switched, key, site_id)
      {:ok, on?}
    end
  end

  @doc "Names what the store's switch of `module` goes by: its `plugin`, else its own `key`."
  @spec plugin_key(module()) :: String.t()
  def plugin_key(module) do
    %{plugin: plugin, key: key} = module.__contract_values__()
    plugin || key
  end

  @doc "The modules started on `event`, in the order they run."
  @spec running(String.t()) :: [module()]
  def running(event) do
    case ModuleStateCompiler.event_module(event) do
      nil -> []
      compiled -> Enum.map(compiled.initialize().plugins, & &1.name)
    end
  end

  @doc "Whether `module` is a plugin made with one of Commerce's contracts."
  @spec contract?(module()) :: boolean()
  def contract?(module),
    do: Code.ensure_loaded?(module) and function_exported?(module, :__contract_values__, 0)

  defp of_kind?(module, kind),
    do: contract?(module) and is_struct(module.__contract_values__(), kind)

  defp switched?(key, default, site_id),
    do: Settings.get(switch_key(key), default, site_id) == true

  defp switch_key(key), do: "commerce.plugin.#{key}.on"
end
