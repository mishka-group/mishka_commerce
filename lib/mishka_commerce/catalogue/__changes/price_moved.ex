# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.PriceMoved do
  @moduledoc """
  After a variant's own price changed: its product counts a version up, so an editor that has it open and
  the plugins are told, and the sets that follow the price move with it (`MishkaCommerce.Catalogue.SetPrice`). The least
  price that each of them keeps is written last (`MishkaCommerce.Catalogue.OnSale`).
  """

  use Ash.Resource.Change

  alias MishkaCommerce.Catalogue.{OnSale, Product, SetPrice}

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    Ash.Changeset.after_action(changeset, fn _changeset, variant ->
      product =
        Product
        |> Ash.get!(variant.product_id, tenant: variant.site_id, authorize?: false)
        |> SetPrice.touch!()

      with :ok <- SetPrice.follow(product, [variant.id], actor),
           :ok <- OnSale.of_products([product.id], product.site_id),
           do: {:ok, variant}
    end)
  end
end
