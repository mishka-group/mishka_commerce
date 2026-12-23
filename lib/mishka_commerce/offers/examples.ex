# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Examples do
  @moduledoc """
  Three carts to try a discount on before a buyer does: a small one, a usual one and a big one, of what the store sells now.
  A store that sells nothing yet gets carts of two example things.

  They are made of the prices of the live products until the store has orders to take three real carts from. The price of
  the delivery is an example, about the same in every store.

  A store with one product has it once, on one line, however many a cart would pick.
  """

  require Ash.Query

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.Helpers.Worth
  alias MishkaCommerce.Offers.Cart

  @delivery 7
  @things [20, 45]

  @type example :: %{
          key: :small | :usual | :big,
          cart: Cart.t(),
          lines: [
            %{
              name: String.t() | nil,
              quantity: pos_integer(),
              unit: Money.t(),
              variant: Variant.t() | nil
            }
          ]
        }

  @doc "The three carts, the small one first."
  @spec carts(String.t(), String.t()) :: [example()]
  def carts(site_id, currency) do
    things = sold(site_id, currency)
    at = fn share -> Enum.at(things, trunc((length(things) - 1) * share)) end
    [low, usual, high] = [at.(0.1), at.(0.5), at.(0.9)]

    [
      cart(:small, [{low, 1}], currency),
      cart(:usual, [{usual, 1}, {low, 2}], currency),
      cart(:big, [{high, 2}, {usual, 3}], currency)
    ]
  end

  defp sold(site_id, currency) do
    [main | _others] = Languages.site(site_id)

    Variant
    |> Ash.Query.filter(active and not is_nil(price) and product.status == :live)
    |> Ash.Query.select([
      :id,
      :sku,
      :price,
      :weight_grams,
      :option_values,
      :kind_data,
      :product_id
    ])
    |> Ash.Query.load(product: [name_in: %{language: main}])
    |> Ash.Query.sort(price_worth: :asc, id: :asc)
    |> Ash.Query.limit(500)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> case do
      [] ->
        Enum.map(
          @things,
          &%{name: nil, unit: example(&1, currency), product_id: nil, variant: nil}
        )

      variants ->
        Enum.map(
          variants,
          &%{
            name: &1.product.name_in,
            unit: &1.price,
            product_id: &1.product_id,
            variant: &1
          }
        )
    end
  end

  @doc "About what `dollars` are worth in `currency`, for a price nobody has set."
  @spec example(pos_integer(), String.t()) :: Money.t()
  def example(dollars, currency), do: Amount.of(currency, dollars * Worth.scale(currency))

  defp cart(key, picked, currency) do
    lines =
      picked
      |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
      |> Enum.map(fn {thing, counts} -> Map.put(thing, :quantity, Enum.sum(counts)) end)
      |> Enum.sort_by(& &1.unit, {:desc, Amount})

    {:ok, cart} =
      Cart.builder(%{
        currency: currency,
        delivery: example(@delivery, currency),
        lines: lines |> Enum.with_index() |> Enum.map(&line/1)
      })

    %{key: key, cart: cart, lines: lines}
  end

  defp line({thing, index}) do
    thing
    |> Map.take([:unit, :quantity, :product_id])
    |> Map.reject(&match?({_key, nil}, &1))
    |> Map.put(:id, "line-#{index}")
  end
end
