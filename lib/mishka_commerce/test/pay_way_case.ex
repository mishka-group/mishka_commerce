# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.PayWayCase do
  @moduledoc """
  What a way to pay (`MishkaCommerce.Plugin.PayWay`) keeps, beside what every plugin does
  (`MishkaCommerce.Test.PluginCase`):

      defmodule MyShop.Pay.WalletTest do
        use MishkaCommerce.Test.PayWayCase, plugin: MyShop.Pay.Wallet, async: true
      end

  With `sale:` (`%{total: Money, delivery: map | nil}`) one with `fits?/2` is asked about it too.
  """

  use ExUnit.CaseTemplate

  alias MishkaCommerce.Pay.WayInfo
  alias MishkaCommerce.Plugin.PayWay

  @behaviour MishkaCommerce.Test.PluginCase

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it is a way of its provider, where it is on", &listed/1},
      {"no other way has its name", &alone/1},
      {"its keys say what is secret", &keys/1},
      {"it answers whether it can pay a sale", &fits/1}
    ]
  end

  defp listed(%{plugin: plugin, store: store, other: other}) do
    way = plugin.__contract_values__()
    methods = &Enum.map(PayWay.of(way.provider, &1.site.id), fn info -> info.method end)
    assert way.method in methods.(store)
    refute way.method in methods.(other)
  end

  defp alone(%{plugin: plugin}) do
    way = plugin.__contract_values__()
    key = WayInfo.key(way)
    ways = Enum.map(MishkaCommerce.Plugins.installed(PayWay), & &1.__contract_values__())
    assert Enum.count(ways, &(WayInfo.key(&1) == key)) == 1, "#{key} is the name of two ways"
  end

  defp keys(%{plugin: plugin}) do
    case plugin.__contract_values__().keys do
      nil -> :ok
      module -> MishkaCommerce.Test.PluginCase.settings!(plugin, module)
    end
  end

  defp fits(%{plugin: plugin, store: store} = checked) do
    with true <- function_exported?(plugin, :fits?, 2), %{sale: sale} <- checked do
      assert is_boolean(plugin.fits?(sale, store.site.id))
    end
  end
end
