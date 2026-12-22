# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.OneDefault do
  @moduledoc """
  An address that becomes the default to send to, or to bill, takes it off the one that was. It runs while the
  customer is locked (`MishkaCommerce.Buyers.Changes.StillHere`), so two at once leave one default.
  """

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_action(changeset, fn changeset ->
      Enum.each([:default_ship, :default_bill], &taken_off(changeset, &1))
      changeset
    end)
  end

  defp taken_off(%{valid?: false}, _which), do: :ok

  defp taken_off(%{resource: resource, tenant: site_id} = changeset, which) do
    case Changeset.fetch_change(changeset, which) do
      {:ok, true} ->
        customer_id = Changeset.get_attribute(changeset, :customer_id)

        resource
        |> Ash.Query.filter(customer_id == ^customer_id and ^ref(which) == true)
        |> Ash.bulk_update!(:system_not_default, %{which => false},
          tenant: site_id,
          authorize?: false,
          strategy: [:atomic, :stream]
        )

      _kept ->
        :ok
    end
  end
end
