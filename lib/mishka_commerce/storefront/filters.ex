# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Filters do
  @moduledoc """
  What narrows a list of the shop, as the store chose it (`commerce.storefront.filters`): `"price"`, `"in_stock"`, and an option
  of its products by its name, `"option:Size"`. A store that never chose has the price, the stock and the option most of its
  products have.

  `of/1` is what the form of a list draws: each filter with its choices. The options and their values are the same for every
  visitor and change seldom, so they are kept in memory (`MishkaCommerce.Storefront.Kept`), read from the newest five thousand.
  """

  alias MishkaCommerce.Catalogue.OptionType
  alias MishkaCommerce.Settings
  alias MishkaCommerce.Storefront.{Kept, Visitor}

  @setting "commerce.storefront.filters"
  @first "option"
  @most_read 5_000
  @most_values 60

  @doc "The filters the store offers: `price`, `in_stock`, `option:<name>`."
  @spec offered(String.t()) :: [String.t()]
  def offered(site_id) do
    @setting
    |> Settings.get(site_id)
    |> Enum.flat_map(fn
      @first -> for {name, _values} <- Enum.take(options(site_id), 1), do: "option:" <> name
      chosen -> [chosen]
    end)
  end

  @doc "The options to choose from in a list, each with its values, in the order the store has them."
  @spec of(Visitor.t()) :: [%{name: String.t(), values: [String.t()]}]
  def of(%Visitor{site_id: site_id}) do
    all = Map.new(options(site_id))

    for "option:" <> name <- offered(site_id),
        values = all[name],
        do: %{name: name, values: values}
  end

  @doc "Every option of the live products with its values, the one most products have first."
  @spec options(String.t()) :: [{String.t(), [String.t()]}]
  def options(site_id), do: Kept.of(site_id, :options, fn -> counted(site_id) end)

  defp counted(site_id) do
    OptionType
    |> Ash.Query.for_read(:public_read, %{}, tenant: site_id)
    |> Ash.Query.select([:id, :site_id, :name, :values])
    |> Ash.Query.unset(:sort)
    |> Ash.Query.sort(id: :desc)
    |> Ash.Query.limit(@most_read)
    |> Ash.read!()
    |> Enum.group_by(& &1.name, & &1.values)
    |> Enum.sort_by(fn {name, lists} -> {-length(lists), name} end)
    |> Enum.map(fn {name, lists} -> {name, values(lists)} end)
  end

  defp values(lists), do: lists |> Enum.concat() |> Enum.uniq() |> Enum.take(@most_values)
end
