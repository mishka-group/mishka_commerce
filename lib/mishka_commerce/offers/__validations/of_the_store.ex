# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Validations.OfTheStore do
  @moduledoc "The segment a discount is for is one of its own store."

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.Segments

  @impl true
  def validate(%{tenant: site_id} = changeset, _opts, _context) do
    segment_id = Changeset.get_attribute(changeset, :segment_id)

    case is_nil(segment_id) or not Changeset.changing_attribute?(changeset, :segment_id) or
           Segments.known?(segment_id, site_id) do
      true ->
        :ok

      false ->
        {:error,
         field: :segment_id, message: dgettext_noop("errors", "is not a segment of this store")}
    end
  end
end
