# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.GoneQuiet do
  @moduledoc "Marks a parcel on the road as slow, once, unless something was heard of it while the job waited."

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Shipment

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_action(fn %{data: %{id: id, site_id: site_id}} = changeset ->
      parcel =
        Ash.get!(Shipment, id,
          tenant: site_id,
          authorize?: false,
          lock: :for_update,
          load: [:quiet]
        )

      changeset =
        Changeset.set_context(changeset, %{
          commerce_gone_quiet: parcel.quiet and parcel.quiet_at == nil
        })

      if changeset.context.commerce_gone_quiet,
        do: Changeset.force_change_attribute(changeset, :quiet_at, DateTime.utc_now()),
        else: changeset
    end)
    |> Changeset.after_action(fn %{context: context}, parcel ->
      {:ok, Ash.Resource.put_metadata(parcel, :gone_quiet, context.commerce_gone_quiet)}
    end)
  end
end
