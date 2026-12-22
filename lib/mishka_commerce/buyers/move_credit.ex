# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.MoveCredit do
  @moduledoc """
  The store credit of a merged customer goes to the one who stays, as two lines of the ledger: taken from the
  one and given to the other (`MishkaCommerce.Buyers.Merge`). No line of either is changed.
  """

  use Ash.Resource.Actions.Implementation

  require Ash.Query

  alias MishkaCommerce.Buyers.StoreCredit

  @impl true
  def run(
        %{arguments: %{signal: %{from_id: from_id, to_id: to_id}}, tenant: site_id},
        _opts,
        _context
      ) do
    opts = [tenant: site_id, authorize?: false]
    lines = Ash.Query.filter(StoreCredit, customer_id == ^from_id)

    case Ash.sum!(lines, :amount_minor, opts) || 0 do
      0 ->
        :ok

      left ->
        with {:ok, _taken} <- line(from_id, :take, left, opts),
             {:ok, _given} <- line(to_id, :add, left, opts),
             do: :ok
    end
  end

  defp line(customer_id, way, amount, opts) do
    StoreCredit
    |> Ash.Changeset.for_create(
      :system_moved,
      %{customer_id: customer_id, way: way, amount: amount},
      opts
    )
    |> Ash.create()
  end
end
