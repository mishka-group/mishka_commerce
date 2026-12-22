# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.InCurrency do
  @moduledoc "Writes down the currency the amounts of a new row are in: the store's, on that day."

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset

  @impl true
  def change(%{tenant: site_id} = changeset, _opts, _context) when is_binary(site_id) do
    case MishkaCommerce.public_store_profile(
           tenant: site_id,
           authorize?: false,
           not_found_error?: false
         ) do
      {:ok, %{currency: currency}} ->
        Changeset.force_change_attribute(changeset, :currency, currency)

      _no_store ->
        Changeset.add_error(changeset,
          field: :site_id,
          message: dgettext_noop("errors", "This site is not a store yet.")
        )
    end
  end

  def change(changeset, _opts, _context), do: changeset
end
