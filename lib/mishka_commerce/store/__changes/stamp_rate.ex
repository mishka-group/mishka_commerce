# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Changes.StampRate do
  @moduledoc """
  Keeps with a typed rate when it was typed and for which currency of the store
  (`MishkaCommerce.Store.ShownCurrency`), so it is not used after the store charges in another one.
  """

  use Ash.Resource.Change

  alias Ash.Changeset

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_action(changeset, fn changeset ->
      %{currency: base} = MishkaCommerce.public_store_profile!(tenant: changeset.tenant)

      Changeset.force_change_attributes(changeset, %{
        rate_from: base,
        rate_at: DateTime.utc_now(:second)
      })
    end)
  end
end
