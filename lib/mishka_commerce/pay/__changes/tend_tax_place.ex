# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.TendTaxPlace do
  @moduledoc """
  The work of the job `:tend` of `MishkaCommerce.Pay.TaxRegistration` (`MishkaCommerce.Pay.TaxPlacing.run/1`), outside a
  transaction.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Pay.TaxPlacing

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_transaction(changeset, fn %{data: place} = changeset ->
      _how_it_went = TaxPlacing.run(place)
      changeset
    end)
  end
end
