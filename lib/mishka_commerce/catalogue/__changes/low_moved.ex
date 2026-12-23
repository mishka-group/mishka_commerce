# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.LowMoved do
  @moduledoc """
  After the number a variant is low from changed: its product, and the sets it is in, keep how many of their variants run low
  (`MishkaCommerce.Catalogue.OnSale`).
  """

  use Ash.Resource.Change

  alias MishkaCommerce.Catalogue.OnSale

  @impl true
  def change(changeset, _opts, _context) do
    Ash.Changeset.after_action(changeset, fn _changeset, %{id: id, site_id: site_id} = variant ->
      :ok = OnSale.of_variants([id], site_id)
      {:ok, variant}
    end)
  end
end
