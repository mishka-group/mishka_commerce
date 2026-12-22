# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.TakenBack do
  @moduledoc """
  Deletes a discount or brings it back, with its codes. One that runs is refused: it is paused first. A code
  that another discount took meanwhile keeps the deleted one away.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Offers.Codes

  @impl true
  def change(changeset, [way: way], _context) do
    at = if way == :remove, do: DateTime.utc_now()

    changeset
    |> Changeset.before_action(&stopped(&1, way))
    |> Changeset.force_change_attribute(:removed_at, at)
    |> Changeset.after_action(fn %{data: %{removed_at: was}}, discount ->
      with :ok <- Codes.retire(discount, was, at), do: {:ok, discount}
    end)
  end

  defp stopped(changeset, :restore), do: changeset

  defp stopped(%{data: %{id: id}, tenant: site_id} = changeset, :remove) do
    case MishkaCommerce.system_lock_discount(id, tenant: site_id, authorize?: false) do
      {:ok, %{state: :on}} ->
        Codes.wrong(
          changeset,
          :status,
          dgettext_noop(
            "errors",
            "Pause it first. A discount that works at the checkout cannot be deleted in one press."
          )
        )

      _stopped ->
        changeset
    end
  end
end
