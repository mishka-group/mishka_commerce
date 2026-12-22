# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Validations.RoomForPlace do
  @moduledoc """
  A store has six places at most, the Shop among them: more is a warehouse system's work. The Shop is made
  first when the store has none, so it stays the first (`MishkaCommerce.Stock.Places`).
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Stock.{Location, Places}

  @impl true
  def validate(changeset, _opts, _context) do
    case changeset.tenant || Map.get(changeset.data, :site_id) ||
           Ash.Changeset.get_attribute(changeset, :site_id) do
      nil -> :ok
      site_id -> room(site_id)
    end
  end

  defp room(site_id) do
    Places.main(site_id)

    places = Ash.Query.filter(Location, active)

    case Ash.count!(places, tenant: site_id, authorize?: false) < Places.most() do
      true ->
        :ok

      false ->
        {:error,
         InvalidAttribute.exception(
           field: :name,
           message:
             dgettext_noop(
               "errors",
               "A store holds 6 places. More than that is the work of a warehouse plugin."
             )
         )}
    end
  end
end
