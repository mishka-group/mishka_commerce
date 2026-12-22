# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.TaxServiceCase do
  @moduledoc """
  What a tax service (`MishkaCommerce.Plugin.TaxService`) keeps, beside what every plugin does
  (`MishkaCommerce.Test.PluginCase`):

      defmodule MyShop.FixedTaxTest do
        use MishkaCommerce.Test.TaxServiceCase, plugin: MyShop.FixedTax, async: true
      end

  With `ready: {module, function}`, which is given the store and does what the service needs there (connects a
  provider with a stub), it also counts a cart of two lines and a delivery, and adds up.
  """

  use ExUnit.CaseTemplate

  alias MishkaCommerce.Money
  alias MishkaCommerce.Pay.{TaxAnswer, TaxRequest}

  @behaviour MishkaCommerce.Test.PluginCase

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it says whether it can count, and why not", &stated/1},
      {"it counts a cart, and adds up", &counted/1}
    ]
  end

  defp stated(%{plugin: plugin, other: other}) do
    case plugin.state(other.site.id) do
      :on -> :ok
      {:off, sentence} -> assert is_binary(sentence) and String.trim(sentence) != ""
    end
  end

  defp counted(%{plugin: plugin, store: store, ready: {module, function}}) do
    apply(module, function, [store])
    assert plugin.state(store.site.id) == :on

    for in_prices <- [true, false] do
      request = request(store, in_prices)
      assert {:ok, %TaxAnswer{} = answer} = plugin.calculate(request)
      assert {answer.site_id, answer.currency} == {store.site.id, request.currency}
      assert answer.in_prices == in_prices

      lines = Enum.map(request.lines, &TaxAnswer.of_line(answer, &1.reference))
      assert Enum.sum(lines) + answer.delivery_minor == answer.tax_minor
      assert :ok = plugin.record(answer, Ecto.UUID.generate())
    end
  end

  defp counted(_not_ready), do: :ok

  defp request(store, in_prices) do
    currency = store.profile.currency
    amount = &(&1 |> Money.new(currency) |> elem(1))

    {:ok, request} =
      TaxRequest.builder(%{
        site_id: store.site.id,
        currency: currency,
        in_prices: in_prices,
        address: %{country: "US", postal_code: "10001", state: "NY"},
        lines: [
          %{reference: "one", amount: amount.(1000), quantity: 1},
          %{reference: "two", amount: amount.(2500), quantity: 3}
        ],
        delivery: amount.(500)
      })

    request
  end
end
