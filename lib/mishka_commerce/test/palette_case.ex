# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.PaletteCase do
  @moduledoc """
  What the colours of a store keep (`MishkaCommerce.Plugin.Palette`), beside the contract of every plugin:

      defmodule MyShop.AutumnTest do
        use MishkaCommerce.Test.PaletteCase, plugin: MyShop.Autumn, async: true
      end

  Each is a colour of six digits, no two are the same, and a store that has it on gets them in their order.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Catalogue.{Look, Looks}
  alias MishkaCommerce.Test

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"its colours are written with six digits, each once", &colors/1},
      {"a store that has it on gets them", &given/1}
    ]
  end

  defp colors(%{plugin: plugin, store: %{site: site}}) do
    colors = plugin.colors(site.id)
    assert [_one | _more] = colors
    assert colors == Enum.uniq(colors)
    for color <- colors, do: assert({:ok, _read} = Look.color(color))
  end

  defp given(%{plugin: plugin, store: %{site: site} = store}) do
    Test.plug_in(store, plugin)

    assert Looks.palette(site.id) ==
             for(color <- plugin.colors(site.id), do: elem(Look.color(color), 1))
  end
end
