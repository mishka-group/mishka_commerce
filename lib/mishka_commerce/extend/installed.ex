# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Installed do
  @moduledoc """
  The plugins of the install, read from the registry of mishka_installer: there is no second list. A plugin is every module
  that goes by one key (`MishkaCommerce.Plugins.plugin_key/1`), so its flow step, its filter and its report are one plugin with
  one switch.

      Installed.all()
      #=> [%{key: "my_shop.points", name: "Loyalty points", parts: [%{event: "commerce:order:steps", ...}], ...}]

  A plain mishka_installer hook of another package on a `commerce:*` event runs for every store and has no switch. It is
  listed by its package, `app:my_package`.

  What Commerce brings itself is left out: its own keys have no dot in them, as another package's must.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCoreWeb.Live.Admin.PageParts
  alias MishkaCommerce.Extend.Points
  alias MishkaCommerce.{Plugins, Slot}
  alias MishkaInstaller.Event.Event

  @typedoc "One thing a plugin adds: the module, the name it joins at, and its own words."
  @type part :: %{
          module: module(),
          event: String.t(),
          sort: Points.sort(),
          label: String.t(),
          summary: String.t(),
          order: integer(),
          started: boolean()
        }

  @typedoc "A plugin. `mark` is a struct of `MishkaCommerce.Plugin.Base` or nil, `settings` a guarded_struct module or nil."
  @type t :: %{
          key: String.t(),
          name: String.t(),
          summary: String.t(),
          maker: String.t() | nil,
          version: String.t() | nil,
          mark: map() | nil,
          switch: boolean(),
          always_on: boolean(),
          started: boolean(),
          settings: module() | nil,
          modules: [module()],
          parts: [part()]
        }

  @doc "Every plugin, by its name."
  @spec all() :: [t()]
  def all do
    registered()
    |> Enum.group_by(&key(&1.name, &1.extension))
    |> Enum.reject(fn {key, _entries} -> own?(key) end)
    |> Enum.map(fn {key, entries} -> plugin(key, entries) end)
    |> Enum.sort_by(&String.downcase(&1.name))
  end

  @doc "The plugin that goes by `key`."
  @spec fetch(String.t()) :: {:ok, t()} | :error
  def fetch(key) do
    case Enum.find(all(), &(&1.key == key)) do
      nil -> :error
      plugin -> {:ok, plugin}
    end
  end

  @doc "The modules made with a contract of Commerce that go by `key`, Commerce's own ones too."
  @spec modules(String.t()) :: [module()]
  def modules(key) do
    for %{name: module} <- registered(),
        Plugins.contract?(module),
        Plugins.plugin_key(module) == key,
        uniq: true,
        do: module
  end

  @doc "The settings struct of the plugin `key`, or nil."
  @spec settings(String.t()) :: module() | nil
  def settings(key), do: key |> modules() |> Enum.find_value(& &1.__contract_values__().settings)

  @doc "The key a module is counted and listed by, nil for one of nobody's package."
  @spec key(module()) :: String.t() | nil
  def key(module), do: key(module, nil)

  @doc "Whether the plugin `key` is a piece of Commerce itself."
  @spec own?(String.t()) :: boolean()
  def own?("app:" <> app), do: app == "mishka_commerce"
  def own?(key), do: not String.contains?(key, ".")

  defp key(module, extension) do
    if Plugins.contract?(module) do
      Plugins.plugin_key(module)
    else
      app = Application.get_application(module) || extension
      if app, do: "app:#{app}"
    end
  end

  defp registered do
    for %{event: event, name: module} = entry <- Event.get(), ours?(event, module), do: entry
  end

  defp ours?("commerce:" <> _name = event, _module),
    do: Points.sort(event) in [:list, :question, :notice]

  defp ours?(event, module) do
    event == PageParts.event() and Plugins.contract?(module) and
      is_struct(module.__contract_values__(), Slot)
  end

  defp plugin(key, entries) do
    parts = entries |> Enum.map(&part/1) |> Enum.sort_by(&{&1.event, &1.order, &1.label})
    modules = parts |> Enum.map(& &1.module) |> Enum.uniq()
    declared = for module <- modules, Plugins.contract?(module), do: module.__contract_values__()
    lead = Enum.find(declared, List.first(declared), &(&1.key == key))
    app = modules |> Enum.find_value(&Application.get_application/1)

    Map.merge(words(lead, key, app), %{
      key: key,
      maker: first(lead, declared, :maker),
      version: version(app || hd(entries).extension),
      mark: first(lead, declared, :mark),
      switch: lead != nil,
      always_on: Enum.any?(declared, & &1.always_on),
      started: Enum.any?(parts, & &1.started),
      settings: first(lead, declared, :settings),
      modules: modules,
      parts: parts
    })
  end

  defp first(nil, _declared, _field), do: nil
  defp first(lead, declared, field), do: Enum.find_value([lead | declared], &Map.get(&1, field))

  defp words(nil, "app:" <> package, app) do
    %{
      name: package,
      summary: described(app) || gettext("A package that joins Commerce with a hook of its own.")
    }
  end

  defp words(%{label: label, summary: summary}, _key, _app),
    do: %{name: said(label), summary: said(summary)}

  defp described(app) do
    case app && Application.spec(app, :description) do
      [_first | _rest] = text -> to_string(text)
      _none -> nil
    end
  end

  defp version(app) do
    case Application.spec(app, :vsn) do
      nil -> nil
      version -> to_string(version)
    end
  end

  defp part(%{event: event, name: module, status: status}) do
    declared = if Plugins.contract?(module), do: module.__contract_values__()
    event = place(declared) || event

    %{
      module: module,
      event: event,
      sort: Points.sort(event),
      label: if(declared, do: said(declared.label), else: Points.words(event)),
      summary: if(declared, do: said(declared.summary), else: ""),
      order: order(declared),
      started: status == :started and Code.ensure_loaded?(module)
    }
  end

  defp place(%Slot{place: place}), do: place
  defp place(_another), do: nil

  defp order(%Slot{order: order}), do: order
  defp order(%{priority: priority}), do: priority
  defp order(nil), do: 100

  defp said(text), do: Gettext.gettext(MishkaCmsCore.Gettext, text)
end
