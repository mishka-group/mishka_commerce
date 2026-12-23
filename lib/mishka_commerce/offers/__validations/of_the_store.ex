# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Validations.OfTheStore do
  @moduledoc """
  The segment, the products and the collections a discount is for are of its own store. Only what a save adds is looked at, so
  a discount whose collection was deleted since can still be changed.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.Segments
  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Catalogue.Collections

  @impl true
  def validate(%{tenant: site_id} = changeset, _opts, _context) do
    cond do
      not known?(added(changeset, :segment_id), &Segments.known?(hd(&1), site_id)) ->
        {:error,
         field: :segment_id, message: dgettext_noop("errors", "is not a segment of this store")}

      not known?(added(changeset, :collection_ids), &Collections.known?(&1, site_id)) ->
        {:error,
         field: :collection_ids,
         message: dgettext_noop("errors", "has a collection that is not of this store")}

      not known?(added(changeset, :product_ids), &Catalogue.known?(&1, site_id)) ->
        {:error,
         field: :product_ids,
         message: dgettext_noop("errors", "has a product that is not of this store")}

      true ->
        :ok
    end
  end

  defp added(changeset, field) do
    before = changeset.data |> Map.get(field) |> List.wrap()
    changeset |> Changeset.get_attribute(field) |> List.wrap() |> Kernel.--(before)
  end

  defp known?([], _of_the_store?), do: true
  defp known?(ids, of_the_store?), do: of_the_store?.(ids)
end
