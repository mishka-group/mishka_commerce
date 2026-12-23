# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.OnPurpose do
  @moduledoc """
  Makes a discount one for everything the store sells, or for every buyer, as the seller asked in so many words
  (`for_everything`, `for_everybody`). An empty list alone does not say it once what stood in it is deleted
  (`MishkaCommerce.Offers.Validations.NeverWider`).
  """

  use Ash.Resource.Change

  alias Ash.Changeset

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> asked(:for_everything, %{product_ids: [], collection_ids: []})
    |> asked(:for_everybody, %{segment_id: nil})
  end

  defp asked(changeset, argument, open) do
    if Changeset.get_argument(changeset, argument),
      do: Changeset.force_change_attributes(changeset, open),
      else: changeset
  end
end
