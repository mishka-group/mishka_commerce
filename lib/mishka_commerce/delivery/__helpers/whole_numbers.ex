# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Helpers.WholeNumbers do
  @moduledoc """
  What the carts and the orders still say in whole numbers of the smallest unit, as the amounts the delivery takes. It goes when
  they keep amounts themselves (ADR 0047).
  """

  alias MishkaCommerce.Money, as: Old

  @names [unit_minor: :unit, discount_minor: :discount]

  @doc "The facts of a request, its lines with amounts in the currency the store charges in."
  @spec facts(map()) :: map()
  def facts(%{lines: [%{unit_minor: _minor} | _more] = lines, site_id: site_id} = facts) do
    case MishkaCommerce.public_store_profile(
           tenant: site_id,
           authorize?: false,
           not_found_error?: false
         ) do
      {:ok, %{currency: currency}} -> %{facts | lines: Enum.map(lines, &line(&1, currency))}
      _no_store -> %{facts | lines: []}
    end
  end

  def facts(facts), do: facts

  @doc "A line with amounts in place of whole numbers."
  @spec line(map(), String.t()) :: map()
  def line(line, currency) do
    Enum.reduce(@names, line, fn {old, name}, line ->
      case Map.pop(line, old) do
        {nil, line} -> line
        {minor, line} -> Map.put(line, name, Old.at(minor, currency))
      end
    end)
  end

  @doc "The options of `MishkaCommerce.Delivery.choose/3`: `seen_minor: -1` is one who saw no price."
  @spec seen(keyword()) :: keyword()
  def seen(opts) do
    case Keyword.pop(opts, :seen_minor) do
      {-1, opts} -> [{:seen, nil} | opts]
      {nil, opts} -> opts
    end
  end

  @doc "An amount as the whole number a snapshot has."
  @spec minor(Money.t()) :: integer()
  def minor(%Money{} = amount), do: Old.from_pay(amount).minor
end
