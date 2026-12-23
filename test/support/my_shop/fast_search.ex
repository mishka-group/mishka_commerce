# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.FastSearch do
  @moduledoc "Answers who looks for a present with the products whose type is Gift."

  use MishkaCommerce.Plugin.SearchSource,
    key: "my_shop.fast_search",
    label: "Gift search",
    summary: "Shows your gifts to who looks for a present."

  require Ash.Query

  alias MishkaCommerce.Catalogue.Product

  @impl true
  def search(%{words: "present", limit: limit}, site_id) do
    gifts =
      Product
      |> Ash.Query.for_read(:public_read, %{}, tenant: site_id)
      |> Ash.Query.filter(type == "Gift")
      |> Ash.Query.select([:id])
      |> Ash.Query.limit(limit)
      |> Ash.read!()

    {:ok, Enum.map(gifts, & &1.id)}
  end

  def search(_asked, _site_id), do: :pass
end
