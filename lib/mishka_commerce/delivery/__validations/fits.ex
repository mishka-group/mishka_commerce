# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Validations.Fits do
  @moduledoc """
  That a rate belongs to a zone the store has, one of at most 20, and that it says how long it takes in whole days or hours:
  "3 to 5 days".
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.{ShippingRate, ShippingZone}

  @most 20

  @impl true
  def validate(changeset, _opts, _context) do
    with :ok <- takes(Changeset.get_attribute(changeset, :takes)), do: zone(changeset)
  end

  defp takes(empty) when empty in [nil, ""], do: :ok

  defp takes(text) do
    cond do
      not Regex.match?(~r/\p{Nd}/u, text) ->
        {:error,
         field: :takes, message: dgettext_noop("errors", "Say how long, such as 3 to 5 days.")}

      Regex.match?(~r/\p{Nd}[.,٫]\p{Nd}/u, text) ->
        {:error,
         field: :takes,
         message: dgettext_noop("errors", "Use whole days or hours, such as 3 to 5 days.")}

      true ->
        :ok
    end
  end

  defp zone(%{action_type: :create, tenant: site_id} = changeset) when is_binary(site_id) do
    changeset |> Changeset.get_attribute(:zone_id) |> of_the_store(site_id)
  end

  defp zone(_as_it_was), do: :ok

  defp of_the_store(nil, _site_id), do: :ok

  defp of_the_store(zone_id, site_id) do
    ShippingZone
    |> Ash.Query.filter(id == ^zone_id and is_nil(removed_at))
    |> Ash.exists?(tenant: site_id, authorize?: false)
    |> case do
      true ->
        room(zone_id, site_id)

      false ->
        {:error, field: :zone_id, message: dgettext_noop("errors", "Pick a zone of this store.")}
    end
  end

  defp room(zone_id, site_id) do
    ShippingRate
    |> Ash.Query.filter(zone_id == ^zone_id and is_nil(removed_at))
    |> Ash.count!(tenant: site_id, authorize?: false)
    |> case do
      count when count < @most ->
        :ok

      _full ->
        message = dgettext_noop("errors", "A zone has at most 20 rates. Delete one first.")
        {:error, field: :zone_id, message: message}
    end
  end
end
