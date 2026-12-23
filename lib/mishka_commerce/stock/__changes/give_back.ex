# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Changes.GiveBack do
  @moduledoc "Gives the units of a hold that just ended back to their places, in the same transaction."

  use Ash.Resource.Change

  alias MishkaCommerce.Catalogue.OnSale
  alias MishkaCommerce.Stock.Keep

  @expired [:mishka_cms, :commerce_stock, :hold_expired]

  @impl true
  def change(changeset, _opts, _context) do
    Ash.Changeset.after_action(changeset, fn _changeset, %{site_id: site_id} = hold ->
      ids = Keep.give_all(hold, site_id)
      OnSale.of_variants(ids, site_id)

      :telemetry.execute(@expired, %{variants: length(ids)}, %{site_id: site_id, hold_id: hold.id})

      {:ok, hold}
    end)
  end
end
