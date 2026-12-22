# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.OfTenant do
  @moduledoc """
  Writes on a global row of mishka_pay's (an event of the inbox, a count of refused messages) which store it
  is about, from the tenant it names (`MishkaCommerce.Pay.Tenant`). Nothing for a message no store answers for.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Pay.Tenant

  @impl true
  def change(changeset, _opts, _context) do
    site_id = changeset |> Changeset.get_attribute(:tenant) |> Tenant.site_id()
    Changeset.force_change_attribute(changeset, :site_id, site_id)
  end
end
