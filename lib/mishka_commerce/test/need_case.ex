# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.NeedCase do
  @moduledoc """
  What a plugin that says what waits for a person keeps (`MishkaCommerce.Plugin.Need`), beside the contract of every plugin:

      defmodule MyShop.LateCouriersTest do
        use MishkaCommerce.Test.NeedCase, plugin: MyShop.LateCouriers, async: true
      end

  Every line it answers is one the Overview and the bell can show, each has an id of its own, and a master on All stores is
  answered too.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Numbers.Need
  alias MishkaCommerce.Test

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"its lines are what the Overview and the bell show", &lines/1},
      {"it answers a master on All stores too", &master/1}
    ]
  end

  defp lines(%{plugin: plugin, store: store}), do: store |> Test.actor(:owner) |> fit(plugin)
  defp master(%{plugin: plugin, store: store}), do: store |> Test.actor(:master) |> fit(plugin)

  defp fit(user, plugin) do
    lines = plugin.lines(user)
    for line <- lines, do: assert({:ok, %Need{}} = Need.builder(line))
    ids = Enum.map(lines, & &1.id)
    assert ids == Enum.uniq(ids)
  end
end
