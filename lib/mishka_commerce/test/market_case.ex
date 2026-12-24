# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.MarketCase do
  @moduledoc """
  What a plugin of the Money card keeps (`MishkaCommerce.Plugin.Market`), beside the contract of every plugin:

      defmodule MyShop.BankRatesTest do
        use MishkaCommerce.Test.MarketCase, plugin: MyShop.BankRates, base: "EUR", async: true
      end

  Its rates, when it gives any, are asked for the currency `base:` (USD by default): each is of a currency there is, a
  number the shop can use, and says when it is from. A currency nobody has is answered with a map too, not a failure.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Helpers.Currencies
  alias MishkaCommerce.Store.Helpers.Rates

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it gives rates, has a part of its own, or both", &useful/1},
      {"its rates are numbers a shop can use", &rates/1}
    ]
  end

  defp useful(%{plugin: plugin}) do
    case plugin.info().component do
      nil -> assert gives?(plugin), "#{inspect(plugin)} has neither rates/2 nor a component"
      component -> assert Code.ensure_loaded?(component)
    end
  end

  defp rates(%{plugin: plugin, store: %{site: site}} = checked) do
    if gives?(plugin) do
      assert is_map(plugin.rates("XTS", site.id))

      for {code, said} <- plugin.rates(checked[:base] || "USD", site.id) do
        assert {:ok, _field, _code} = Currencies.code(:currency, code)
        assert %{rate: %Decimal{} = rate, at: %DateTime{}} = said
        assert Rates.rate?(rate), "the rate of #{code} is #{rate}"
      end
    end
  end

  defp gives?(plugin), do: function_exported?(plugin, :rates, 2)
end
