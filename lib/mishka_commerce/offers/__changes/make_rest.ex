# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.MakeRest do
  @moduledoc """
  The work of the job `:make_rest` of `MishkaCommerce.Offers.Discount` (`MishkaCommerce.Offers.MoreCodes.make/2`), outside a
  transaction. A batch that fails fails the job, which is tried again and goes on where it stopped.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Offers.MoreCodes

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_transaction(changeset, fn %{data: discount} = changeset ->
      case MoreCodes.make(discount, Changeset.get_argument(changeset, :asked_by)) do
        :ok -> changeset
        {:error, error} -> Changeset.add_error(changeset, error)
      end
    end)
  end
end
