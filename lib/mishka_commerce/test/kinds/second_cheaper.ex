# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.SecondCheaper do
  @moduledoc """
  A kind of discount to test and to copy from: the second of the same thing costs less. It is the smallest whole
  `MishkaCommerce.Plugin.DiscountKind`, and says what a plugin's kind has to and no more.
  """

  use MishkaCommerce.Plugin.DiscountKind,
    key: "test.second_cheaper",
    label: "Second one cheaper",
    summary: "The second of the same thing costs less."

  alias __MODULE__.Fields
  alias MishkaCommerce.Amount

  defmodule Fields do
    @moduledoc "What a seller fills in: how much the second one is cheaper."
    use GuardedStruct

    guardedstruct do
      field :percent, integer(),
        enforce: true,
        derives: "validate(integer, min_len=1, max_len=100)",
        hint: "Percent off the second one"
    end
  end

  @impl true
  def fields, do: Fields

  @impl true
  def words(%{"percent" => percent}, _currency), do: "The second one #{percent}% off"

  @impl true
  def take_off(%{"percent" => percent}, lines, _currency) do
    off =
      for {%{id: id, unit: unit, quantity: quantity}, _left} <- lines, into: %{} do
        cheaper = Money.mult!(unit, div(quantity, 2))
        {id, Amount.percent(cheaper, percent)}
      end

    {:ok, off}
  end
end
