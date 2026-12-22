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

  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Helpers.Reader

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
    |> Reader.over(user.site_id)
    |> Ash.Query.for_read(
      Reader.action(user.site_id, :read, :master_read),
      %{},
      Reader.opts(user)
    )
    |> Ash.read_one()
  end
end
