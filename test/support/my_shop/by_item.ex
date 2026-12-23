# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.ByItem do
  @moduledoc "A delivery that costs an amount for each item, up to a number of them."

  use MishkaCommerce.Plugin.Rate,
    key: "my_shop.by_item",
    label: "By the number of items",
    summary: "One amount for each item."

  alias __MODULE__.Fields
  alias MishkaCommerce.Amount

  defmodule Fields do
    @moduledoc "What a seller fills in."
    use GuardedStruct

    guardedstruct do
      field :each, integer(),
        enforce: true,
        derives: "validate(integer, min_len=0)",
        hint: "For each item, in the money of the store"

      field :most, integer(),
        default: 20,
        derives: "validate(integer, min_len=1, max_len=100)",
        hint: "The most items it takes"
    end

    @doc "The names a seller reads; without them a field shows its own name."
    def words, do: %{each: %{label: "For each item"}, most: %{label: "Up to"}}
  end

  @impl true
  def fields, do: Fields

  @impl true
  def words(%{"each" => each}, currency),
    do: "#{currency |> Amount.of(each) |> Amount.words()} for each item"

  @impl true
  def price(%{"most" => most}, %{items: items}) when items > most, do: :none

  def price(%{"each" => each}, %{items: items, currency: currency}),
    do: {:ok, Amount.of(currency, each * items)}
end
