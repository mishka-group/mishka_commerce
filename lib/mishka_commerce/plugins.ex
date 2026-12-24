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
      #=> [MyShop.ByItem]

  It reads the event's compiled module and the settings cache, so it costs no query and no plugin is
  called. A module on the event that does not use the kind's contract is left out, and when two have
  one key the first one wins.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Settings
  alias MishkaCommerce.{Events, PluginRun, Topics}
  alias MishkaCommerce.Extend.{Installed, PluginSettings}
  alias MishkaInstaller.Event.ModuleStateCompiler

  @writers ["admin:dashboard:commerce:extend", "admin:api:commerce:extend"]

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
  def on?(key, site_id) when is_binary(key) do
    case Installed.modules(key) do
      [] -> switched?(key, true, site_id)
      modules -> Enum.any?(modules, &on?(&1, site_id))
    end
  end

  def on?(module, site_id) when is_atom(module) do
    if contract?(module) do
      %{always_on: always?, on_by_default: default} = module.__contract_values__()
      always? or switched?(plugin_key(module), default, site_id)
    else
      true
    end
  end

  @doc """
  Turns the plugin `key` on or off for the store, as `actor`, who needs
  `admin:dashboard:commerce:extend`. The pages that show its parts hear it on the `plugins` topic.

  One that says `always_on` is not turned off, and the plugins on `commerce:extend:before_switch_off` may refuse, each
  with a sentence: `{:error, sentence}`. Without a store nothing is turned: that would be a switch of every store at once. A plugin that is turned off because it fails does not hold that by failing there.
  """
  @spec switch(map(), String.t(), boolean(), String.t() | nil) ::
          {:ok, boolean()} | {:error, term()}
  def switch(_actor, _key, _on?, site_id) when site_id in [nil, ""],
    do: {:error, gettext("Pick a store first.")}

  def switch(actor, key, on?, site_id) when is_boolean(on?) and is_binary(site_id) do
    with :ok <- may_turn(on? or not may_switch?(actor, site_id), key, site_id),
         {:ok, _value} <-
           Settings.put_as(actor, switch_key(key), on?,
             site_id: site_id,
             source: :extension,
             category: "commerce"
           ) do
      Topics.tell("plugins", :switched, key, site_id)
      {:ok, on?}
    end
  end

  @doc "Whether `actor` may turn the plugins of the store on and off."
  @spec may_switch?(map() | nil, String.t()) :: boolean()
  def may_switch?(%{site_id: own} = actor, site_id) when own in [nil, site_id],
    do: Settings.permitted?(%{permission: @writers}, actor)

  def may_switch?(_actor, _site_id), do: false

  defp may_turn(true, _key, _site_id), do: :ok

  defp may_turn(false, key, site_id) do
    if Enum.any?(Installed.modules(key), & &1.__contract_values__().always_on),
      do: {:error, gettext("It stays on: another part of the shop stands on it.")},
      else: asked(key, site_id)
  end

  defp asked(key, site_id) do
    case PluginRun.ask(Events.extend_before_switch_off(), %{plugin: key}, site_id, forgive: key) do
      {:ok, _payload} -> :ok
      {:refuse, sentence} -> {:error, sentence}
    end
  end

  @doc """
  What the store filled in on the page of the plugin, as the struct the plugin named (`settings:`), its secrets opened, and
  the struct's own defaults for what nobody filled in. Nil for a plugin without settings, or while they do not fit the struct.

      %MyShop.Rewards.Settings{rate: rate} = MishkaCommerce.Plugins.settings(__MODULE__, site_id)

  It reads the row, so ask once and hand it on. Never put it in a log or an assign of a page.
  """
  @spec settings(module() | String.t(), String.t()) :: struct() | nil
  def settings(module, site_id) when is_atom(module),
    do: module |> plugin_key() |> settings(site_id)

  def settings(key, site_id) when is_binary(key), do: PluginSettings.opened(key, site_id)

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
