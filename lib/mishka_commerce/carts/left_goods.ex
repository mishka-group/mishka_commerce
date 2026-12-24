# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.LeftGoods do
  @moduledoc """
  What is in a left cart as its buyer would find it now, for the email that reminds them: in their language, at the prices of now. What is not sold any more
  is left out. It asks plugins about the prices, so it runs outside a transaction.
  """

  alias MishkaCommerce.{Amount, Catalogue}
  alias MishkaCommerce.Carts.{Cart, Goods, Who}
  alias MishkaCommerce.Mail.{Words, Writer}
  alias MishkaCommerce.Storefront.Visitor

  @doc "The lines and the total, as `MishkaCommerce.Mail.Writer` draws them."
  @spec of(Cart.t(), String.t() | nil) :: %{lines: [map()], rows: [map()]}
  def of(%{site_id: site_id, lines: lines} = cart, language) do
    visitor = Visitor.of(site_id, language)
    who = %Who{site_id: site_id, visitor: visitor, key: cart.visitor}

    Words.speaking(visitor.language, site_id, fn ->
      there = lines |> Goods.lines(who, cart: cart.id) |> Enum.reject(&Goods.gone?/1)
      %{lines: Enum.map(there, &line(&1, site_id)), rows: total(there)}
    end)
  end

  defp line(%{quantity: quantity} = line, site_id) do
    Map.reject(
      %{
        name: line.name,
        note: line.variant_name,
        quantity: MishkaCmsCore.Localized.number(quantity),
        amount: line |> comes_to() |> Amount.words(),
        photo: photo(line.look, site_id),
        color: color(line.look)
      },
      fn {_name, value} -> value in [nil, ""] end
    )
  end

  defp comes_to(%{unit: unit, quantity: quantity}), do: Money.mult!(unit, quantity)

  defp total([]), do: []

  defp total(lines) do
    sum = lines |> Enum.map(&comes_to/1) |> Enum.reduce(&Money.add!/2)
    [Writer.row(:total, Amount.words(sum), true)]
  end

  defp photo(%Catalogue.Look{photo: path}, site_id), do: Writer.photo(path, site_id)
  defp photo(_none, _site_id), do: nil

  defp color(%Catalogue.Look{color: "" <> color}), do: color
  defp color(_none), do: "#e7e5de"
end
