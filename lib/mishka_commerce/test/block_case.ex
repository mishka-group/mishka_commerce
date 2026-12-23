# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.BlockCase do
  @moduledoc """
  What a block keeps (`MishkaCommerce.Plugin.Block`), beside the contract of every plugin:

      defmodule MyShop.SizeGuideTest do
        use MishkaCommerce.Test.BlockCase, plugin: MyShop.SizeGuide, async: false
      end

  The CMS takes its component, each of its attributes is described, and while the plugin is off it draws nothing.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias MishkaCmsCore.Runtime.{LiveViewHelpers, Translations}
  alias MishkaCommerce.{Plugins, Test}
  alias MishkaCommerce.Storefront.Blocks

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"the CMS takes it, and it draws only where the plugin is on", &draws/1},
      {"each of its attributes says what it is for", &described/1}
    ]
  end

  defp draws(%{plugin: plugin, store: store, other: other}) do
    name = plugin.info().component
    assert name in Blocks.ensure!(store.site.id)
    assert Blocks.ensure!(store.site.id) == []
    assert drawn(name, store) != ""

    refute name in Blocks.ensure!(other.site.id)
    refute name in Enum.map(Blocks.all(other.site.id), & &1.component)
    Test.switch!(store, Plugins.plugin_key(plugin), false)
    assert drawn(name, store) == ""
  end

  defp drawn(name, %{site: site}) do
    :ok = Translations.put_site(site.id)

    %{__changed__: nil, component_name: name, site: site.name}
    |> LiveViewHelpers.component()
    |> rendered_to_string()
    |> String.trim()
  end

  defp described(%{plugin: plugin}) do
    for attr <- Map.get(plugin.source(), :attrs, []),
        do: assert(is_binary(attr.name) and is_binary(attr.type) and attr.doc not in [nil, ""])
  end
end
