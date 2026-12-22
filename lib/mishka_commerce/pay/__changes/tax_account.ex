# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.TaxAccount do
  @moduledoc """
  Writes on a new place of `MishkaCommerce.Pay.TaxRegistration` the provider and the set of keys the store counts tax with
  now, or refuses it with the reason there is none.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Pay.Tax

  @impl true
  def change(%{tenant: site_id} = changeset, _opts, _context) do
    case Tax.account(site_id) do
      {:ok, account} ->
        Changeset.force_change_attributes(changeset, account)

      {:off, sentence} ->
        error = InvalidAttribute.exception(field: :country, message: sentence)
        Changeset.add_error(changeset, error)
    end
  end
end
