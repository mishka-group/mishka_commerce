# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.ProductSheet do
  @moduledoc """
  A product as its own page shows it, read once with everything around it:

      {:ok, product} = ProductSheet.read(id, user)

  A user of a store finds the products of that store alone, and a master on All stores those of every store. Whatever the
  product has, it is the same number of queries.
  """

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Product, ProductList}

  @load [
    :listed,
    :is_set,
    :language_states,
    :texts,
    :options,
    photos: [:picture],
    variants: [:listed],
    parts: [:makes, part_variant: [:listed]],
    related: [related_product: [:listed]]
  ]

  @doc "The product `id` for `user`, or `:none` when there is none they may see."
  @spec read(term(), map()) :: {:ok, Product.t()} | :none
  def read(id, user) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         {:ok, %Product{} = product} <- one(id, user) do
      {:ok, product}
    else
      _nothing -> :none
    end
  end

  defp one(id, user) do
    Product
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.load(@load)
    |> ProductList.of(user)
    |> Ash.Query.for_read(action(user), %{}, scope(user))
    |> Ash.read_one()
  end

  defp action(%{site_id: nil}), do: :master_read
  defp action(_of_a_store), do: :read

  defp scope(%{site_id: nil} = master), do: [actor: master]
  defp scope(%{site_id: site_id} = user), do: [actor: user, tenant: site_id]
end
