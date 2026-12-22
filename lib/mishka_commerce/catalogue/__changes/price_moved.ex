# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.PriceMoved do
  @moduledoc """
  After a variant's own price changed: its product counts a version up, so an editor that has it open
  is told, and the sets that follow the price move with it (`MishkaCommerce.Catalogue.SetPrice`).
  """

  use Ash.Resource.Change

  alias MishkaCommerce.Catalogue.{Product, SetPrice}

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    Ash.Changeset.after_action(changeset, fn _changeset, variant ->
      product =
        Product
        |> Ash.get!(variant.product_id, tenant: variant.site_id, authorize?: false)
        |> SetPrice.touch!()

      with {:ok, sets} <- SetPrice.follow(product, [variant.id], actor),
           do: {:ok, Ash.Resource.put_metadata(variant, :followed, sets)}
    end)
  end
end
