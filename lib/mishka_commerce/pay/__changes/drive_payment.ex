# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.DrivePayment do
  @moduledoc """
  The work of the job `:drive` of `MishkaCommerce.Pay.Payment` (`MishkaCommerce.Pay.Driving.drive/1`), outside a
  transaction.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Pay.Driving

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_transaction(changeset, fn %{data: payment} = changeset ->
      _how_it_went = Driving.drive(payment)
      changeset
    end)
  end
end
