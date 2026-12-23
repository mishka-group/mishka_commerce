# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Validations.NotTheLast do
  @moduledoc """
  Pickup needs a place, so the only one is not deleted: pickup is switched off instead. The places are locked, so two
  people who delete the last two leave one. Run it with `before_action?: true`, inside the transaction.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Delivery.PickupPoint
  alias MishkaCommerce.Resources.Helpers.EventLock

  @impl true
  def validate(%{data: %{id: id, name: name, site_id: site_id}}, _opts, _context) do
    :ok = EventLock.wait(PickupPoint, site_id)

    PickupPoint
    |> Ash.Query.filter(is_nil(removed_at))
    |> Ash.Query.sort(:id)
    |> Ash.Query.lock(:for_update)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.reject(&(&1.id == id))
    |> case do
      [] -> only(name)
      _others -> :ok
    end
  end

  defp only(name) do
    {:error,
     InvalidAttribute.exception(
       field: :name,
       message:
         dgettext_noop(
           "errors",
           "%{place} is the only pickup place, and pickup needs one. To stop offering pickup, switch it off above."
         ),
       vars: [place: name]
     )}
  end
end
