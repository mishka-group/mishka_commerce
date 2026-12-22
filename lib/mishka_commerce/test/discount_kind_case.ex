# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.DiscountKindCase do
  @moduledoc """
  What every kind of discount keeps (`MishkaCommerce.Plugin.DiscountKind`), ours and anybody's, as one line:

      defmodule MyShop.PointsTest do
        use MishkaCommerce.Test.DiscountKindCase,
          plugin: MyShop.Points,
          data: %{"points" => 100},
          async: true
      end

  On top of what every plugin of Commerce keeps (`MishkaCommerce.Test.PluginCase`) it proves that:

    * what the seller fills in is a guarded struct that takes the data given, or nothing;
    * it says what it gives in words;
    * it takes whole numbers off the lines it was given, of a currency with cents and of one without;
    * the parts add up to the whole at the checkout, and nothing goes below zero, whatever it answers;
    * the same cart gets the same answer twice.
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Offers.{Apply, Cart, Offer, Offered}

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"what a seller fills in is a guarded struct", &fields/1},
      {"it says what it gives", &words/1},
      {"it takes whole numbers off the lines it was given", &takes/1},
      {"at the checkout the parts add up, and nothing goes below zero", &adds_up/1}
    ]
  end

  defp fields(%{plugin: plugin} = checked) do
    case plugin.fields() do
      nil ->
        assert data(checked) == %{}, "#{inspect(plugin)} asks for nothing, so it is given nothing"

      fields ->
        assert Code.ensure_loaded?(fields) and function_exported?(fields, :builder, 1)
        assert {:ok, _kept} = fields.builder(data(checked))
    end
  end

  defp words(%{plugin: plugin} = checked) do
    words = plugin.words(data(checked), "USD")
    assert is_binary(words) and String.trim(words) != ""
  end

  defp takes(%{plugin: plugin} = checked) do
    for currency <- ["USD", "JPY"] do
      lines = Enum.map(cart(currency).lines, &{&1, &1.unit_minor * &1.quantity})
      assert {:ok, off} = plugin.take_off(data(checked), lines, currency)
      assert {:ok, off} == plugin.take_off(data(checked), lines, currency)
      ids = Enum.map(lines, fn {line, _left} -> line.id end)
      for {id, minor} <- off, do: assert(id in ids and is_integer(minor) and minor >= 0)
    end
  end

  defp adds_up(%{plugin: plugin} = checked) do
    {:ok, offer} =
      Offer.builder(%{
        id: Ash.UUID.generate(),
        name: "A test discount",
        kind: plugin.__contract_values__().key,
        automatic: true
      })

    {:ok, offered} = Offered.builder(%{})
    offer = %{offer | plugin: plugin, data: data(checked)}

    for currency <- ["USD", "JPY"] do
      applied = Apply.apply(cart(currency), %{offered | automatic: [offer]})
      assert applied.lines |> Map.values() |> Enum.sum() == applied.off_minor
      assert applied.off_minor in 0..applied.items_minor
      assert applied.total_minor >= 0
    end
  end

  defp cart(currency) do
    {:ok, cart} =
      Cart.builder(%{
        currency: currency,
        lines: [
          %{id: "one", unit_minor: 2_401, quantity: 3},
          %{id: "two", unit_minor: 999, quantity: 1},
          %{id: "free", unit_minor: 0, quantity: 1}
        ],
        delivery_minor: 700
      })

    cart
  end

  defp data(checked), do: Map.get(checked, :data, %{})
end
