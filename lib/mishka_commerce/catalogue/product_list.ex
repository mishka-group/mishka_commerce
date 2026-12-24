# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.ProductList do
  @moduledoc """
  What the filters of the products list mean, for the table of the page, its price grid and its export alike:

      Product |> ProductList.narrow(:state, "low") |> ProductList.narrow(:q, "mug")

  | Filter | Values |
  |---|---|
  | `:state` | `live`, `draft`, `hidden`, `archived`; `low` and `sold_out` are live products with a variant that is low or sold out, and with nothing left |
  | `:type` | a type of the store |
  | `:q` | words in a name, a tagline, the type, a SKU or an option's value |
  | `:mark` | `waiting`: buyers asked to be told when it is back; `sets`: made of other products |
  | `:collection` | the id of a collection, or `none`: in no collection |
  | `:field` | a custom field on the filters with one of its choices, `custom.glaze=Oat` (`MishkaCommerce.Custom.FieldConditions`) |
  | `:order` | `name`, `stock`, `price` |

  Prices are kept in the smallest unit of the store's currency, so over every store (no `site_id`) they are put in
  order currency by currency.

  A query of variants is asked the same of the product of each. With no `:state` the archived are left out (`shown/2`).
  """

  import Ash.Expr

  require Ash.Query

  alias Ash.Query
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Collections, Variant}
  alias MishkaCommerce.Custom.FieldConditions

  @states ~w(live draft hidden archived)

  @doc "The query narrowed by one filter, or put in its order. A value it does not know changes nothing."
  @spec narrow(Query.t() | module(), atom(), term(), String.t() | nil) :: Query.t()
  def narrow(query, filter, value, site_id \\ nil)

  def narrow(query, :order, order, site_id), do: order(Query.new(query), order, site_id)

  def narrow(query, filter, value, site_id) do
    case asked(filter, value, site_id) do
      nil -> Query.new(query)
      asked -> of_product(Query.new(query), asked)
    end
  end

  defp asked(:collection, "none", site_id), do: Collections.in_none(site_id)

  defp asked(:collection, id, site_id) when is_binary(id) and id != "",
    do: Collections.in_one(id, site_id)

  defp asked(:field, value, site_id) when is_binary(value) and is_binary(site_id),
    do: FieldConditions.picked(value, [:product, :variant], site_id)

  defp asked(filter, value, _site_id), do: asked(filter, value)

  defp asked(:state, state) when state in @states, do: expr(status == ^state)
  defp asked(:state, "low"), do: expr(status == :live and runs_low)
  defp asked(:state, "sold_out"), do: expr(status == :live and sold_out)
  defp asked(:type, type) when is_binary(type) and type != "", do: expr(type == ^type)

  defp asked(:q, text) when is_binary(text) and text != "",
    do: expr(found_by(text: ^String.slice(text, 0, 200)))

  defp asked(:mark, "sets"), do: expr(is_set)
  defp asked(:mark, "waiting"), do: expr(status == :live and asked_for)
  defp asked(_filter, _unknown), do: nil

  defp of_product(%{resource: Variant} = query, asked),
    do: Query.filter(query, exists(product, ^asked))

  defp of_product(query, asked), do: Query.filter(query, ^asked)

  defp order(query, "price", nil),
    do: query |> Query.sort(charged_in: :asc_nils_last) |> cheapest()

  defp order(query, "price", _site_id), do: cheapest(query)
  defp order(query, "stock", _site_id), do: Query.sort(query, units_left: :asc_nils_last)

  defp order(query, "name", site_id) do
    [main | _others] = Languages.site(site_id)
    Query.sort(query, [{:name_in, {%{language: main}, :asc_nils_last}}])
  end

  defp order(query, _unknown, _site_id), do: query

  defp cheapest(%{resource: Variant} = query),
    do: Query.sort(query, price_worth: :asc_nils_last)

  defp cheapest(query), do: Query.sort(query, price_from_worth: :asc_nils_last)

  @doc "The query without the archived products, unless the values of the filters ask for them, or for one product."
  @spec shown(Query.t() | module(), map()) :: Query.t()
  def shown(query, %{product_id: id}) when is_binary(id), do: Query.new(query)
  def shown(query, %{state: state}) when state not in [nil, ""], do: Query.new(query)
  def shown(query, _values), do: of_product(Query.new(query), expr(status != :archived))
end
