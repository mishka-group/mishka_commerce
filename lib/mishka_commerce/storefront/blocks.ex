# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Blocks do
  @moduledoc """
  What a seller finds of the shop in the page builder: the blocks of Commerce (`MishkaCommerce.Storefront.Kit`) and those of the plugins it has on
  (`MishkaCommerce.Plugin.Block`), each with the pages it is on.
  """

  require Ash.Query

  alias MishkaCmsCore.Runtime.{Component, Page}
  alias MishkaCommerce.{Failure, Plugins}
  alias MishkaCommerce.Plugin.Block
  alias MishkaCommerce.Storefront.{BlockSource, Kit}

  @most_pages 500

  @typedoc "A block: `component` is its name in the CMS, `plugin` the one that brings it, `there?` whether the site has it."
  @type t :: %{
          component: String.t(),
          plugin: map() | nil,
          settings: [map()],
          pages: [%{id: String.t(), title: String.t()}],
          there?: boolean()
        }

  @doc "Every block of the store, those of Commerce first."
  @spec all(String.t()) :: [t()]
  def all(site_id) do
    brought = Plugins.infos(Block, site_id)
    kit = Kit.blocks()
    names = Enum.map(kit, & &1.name) ++ Enum.map(brought, & &1.component)
    there = there(site_id, names)
    draws = Map.new(kit, &{&1.name, &1.dependencies})
    pages = site_id |> pages(names) |> Enum.map(&Map.put(&1, :draws, reached(&1.draws, draws)))

    own = for block <- kit, do: %{component: block.name, plugin: nil, settings: block.settings}

    others =
      for info <- brought,
          do: %{component: info.component, plugin: info, settings: settings(info.key, site_id)}

    for %{component: name} = block <- own ++ others do
      on = for page <- pages, name in page.draws, do: Map.take(page, [:id, :title])
      Map.merge(block, %{pages: on, there?: name in there})
    end
  end

  defp settings(key, site_id) do
    with {:ok, plugin} <- Plugins.fetch(Block, key, site_id),
         {:ok, %{attrs: attrs}} <- Failure.guarded(plugin, :source, []) do
      Enum.map(attrs, &(&1 |> text_keys() |> Map.take(["name", "doc", "default", "values"])))
    else
      _none -> []
    end
  end

  defp there(site_id, names) do
    Component
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter((site_id == ^site_id or is_nil(site_id)) and name in ^names)
    |> Ash.Query.select([:id, :name])
    |> Ash.stream!()
    |> Enum.map(& &1.name)
  end

  @doc "The pages of the site that draw one of `names`, each with those it names itself, the newest five hundred."
  @spec pages(String.t(), [String.t()]) :: [
          %{id: String.t(), title: String.t(), draws: [String.t()]}
        ]
  def pages(site_id, names) do
    like = "component_name=\"(" <> Enum.map_join(names, "|", &Regex.escape/1) <> ")\""

    Page
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter(
      site_id == ^site_id and active == true and fragment("? ~ ?", template, ^like)
    )
    |> Ash.Query.select([:id, :title, :template])
    |> Ash.Query.sort(updated_at: :desc)
    |> Ash.Query.limit(@most_pages)
    |> Ash.read!()
    |> Enum.map(&%{id: &1.id, title: &1.title, draws: BlockSource.dependencies(&1.template)})
  end

  defp reached(names, draws) do
    case names |> Enum.flat_map(&Map.get(draws, &1, [])) |> Enum.concat(names) |> Enum.uniq() do
      more when length(more) > length(names) -> reached(more, draws)
      all -> all
    end
  end

  @doc "Whether the plugin `key` is on in the store: what a plugin's block asks before it draws."
  @spec on?(String.t(), String.t()) :: boolean()
  def on?(site_id, key), do: match?({:ok, _plugin}, Plugins.fetch(Block, key, site_id))

  @doc "Writes the blocks of the plugins the store has on and the site lacks, and answers their names. One that is there stays."
  @spec ensure!(String.t()) :: [String.t()]
  def ensure!(site_id) do
    plugins = Plugins.all(Block, site_id)
    there = there(site_id, Enum.map(plugins, & &1.info().component))

    for plugin <- plugins,
        info = plugin.info(),
        info.component not in there,
        {:ok, component} <- [component(plugin)] do
      Ash.create!(Component, Map.put(component, "site_id", site_id),
        action: :master_create,
        authorize?: false,
        context: %{page_code: :package}
      )

      info.component
    end
  end

  @doc "The component of a plugin's block, which draws nothing while the plugin is off; `:error` when its source is none."
  @spec component(module()) :: {:ok, map()} | :error
  def component(plugin) do
    info = plugin.info()

    case Failure.guarded(plugin, :source, []) do
      {:ok, %{template: template} = source} when is_binary(template) ->
        source =
          source
          |> text_keys()
          |> Map.merge(%{
            "name" => info.component,
            "description" => info.summary,
            "icon" => info.icon,
            "template" => while_on(template, info.key)
          })

        {:ok, BlockSource.component(source, "commerce_plugins")}

      _none ->
        :error
    end
  end

  defp while_on(template, key) do
    """
    <%= if MishkaCommerce.Storefront.Blocks.on?(site_id(), #{inspect(key)}) do %>
    #{String.trim_trailing(template)}
    <% end %>\
    """
  end

  defp text_keys(%{} = map), do: map |> Jason.encode!() |> Jason.decode!()
end
