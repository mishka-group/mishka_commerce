# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.DropCodes do
  @moduledoc "Deletes the many codes of a discount, with its row locked, so none is being used meanwhile."

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Offers.{Codes, Helpers}

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.after_action(changeset, fn _changeset, %{id: id, site_id: site_id} = discount ->
      {:ok, _held} = Helpers.lock(id, site_id)
      :ok = Codes.drop_batch(discount)
      {:ok, discount}
    end)
  end
end
