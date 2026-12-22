# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.TendCheckout do
  @moduledoc """
  The work of the job of `MishkaCommerce.Pay.Checkout`: ends what is to be ended at the provider, then reads one
  that is not over. A provider that does not answer changes nothing, and the job comes again.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Pay.{Moves, Tending}

  @impl true
  def change(changeset, _opts, _context), do: Changeset.before_transaction(changeset, &tend/1)

  defp tend(%{data: checkout} = changeset) do
    :ok = Tending.close(checkout)
    if checkout.ended_at == nil, do: look(checkout)
    changeset
  end

  defp look(checkout) do
    case Tending.refresh(checkout) do
      {:ok, _now} -> :ok
      {:error, _not_read} -> Moves.note(checkout, :system_looked, %{})
    end
  end
end
