# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.OfThisStore do
  @moduledoc "Takes a note only for an order of the store it is written in, and keeps whether that is a test order."

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Orders.Order

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_action(changeset, fn %{tenant: site_id} = changeset ->
      id = Changeset.get_attribute(changeset, :order_id)
      opts = [tenant: site_id, authorize?: false, not_found_error?: false]

      case Ash.get!(Order, id, opts) do
        nil ->
          Changeset.add_error(changeset,
            field: :order_id,
            message: dgettext("errors", "This order is not of this store.")
          )

        %{test: test} ->
          Changeset.force_change_attribute(changeset, :test, test)
      end
    end)
  end
end
