# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.MoveAddresses do
  @moduledoc """
  The addresses of a merged customer become those of the one who stays (`MishkaCommerce.Buyers.Merge`). An
  address that was a default stays one only where the one who stays had none, so there is never a second.
  """

  use Ash.Resource.Actions.Implementation

  alias MishkaCommerce.Buyers.Address

  @impl true
  def run(
        %{arguments: %{signal: %{from_id: from_id, to_id: to_id}}, tenant: site_id},
        _opts,
        _context
      ) do
    opts = [tenant: site_id, authorize?: false]
    held = of(to_id, opts)
    ship? = Enum.any?(held, & &1.default_ship)
    bill? = Enum.any?(held, & &1.default_bill)

    from_id
    |> of(opts)
    |> Enum.each(fn address ->
      address
      |> Ash.Changeset.for_update(
        :system_move,
        %{
          customer_id: to_id,
          default_ship: address.default_ship and not ship?,
          default_bill: address.default_bill and not bill?
        },
        opts
      )
      |> Ash.update!()
    end)
  end

  defp of(customer_id, opts) do
    Address
    |> Ash.Query.for_read(:system_of_customer, %{customer_id: customer_id}, opts)
    |> Ash.read!()
  end
end
