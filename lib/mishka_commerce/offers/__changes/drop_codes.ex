# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.DropCodes do
  @moduledoc "Deletes the many codes of a discount, with its row locked, so none is being used or made meanwhile."

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Offers.{Codes, MoreCodes}

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.after_action(changeset, fn _changeset, %{id: id, site_id: site_id} = discount ->
      {:ok, %{codes_waiting: waiting}} =
        MishkaCommerce.system_lock_discount(id, tenant: site_id, authorize?: false)

      :ok = Codes.drop_batch(discount)
      MoreCodes.wait(discount, -waiting)
    end)
  end
end
