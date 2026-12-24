# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Changes.Hand do
  @moduledoc """
  Hands a `MishkaCommerce.Extend.Happening` to every listener of Commerce, before the transaction that deletes it. Each hears it
  whatever became of the one before. When one could not take it the row stays, and the job tries all of them again.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.{Areas, Failure}

  @impl true
  def change(changeset, _opts, _context), do: Changeset.before_transaction(changeset, &handed/1)

  defp handed(%{data: happening} = changeset) do
    case Enum.reject(Areas.listeners(), &took?(&1, happening)) do
      [] ->
        changeset

      left ->
        Changeset.add_error(changeset,
          field: :state,
          message: "not taken by " <> Enum.map_join(left, ", ", &inspect/1)
        )
    end
  end

  defp took?(listener, happening),
    do: Failure.guarded(listener, :happened, [happening]) == {:ok, :ok}
end
