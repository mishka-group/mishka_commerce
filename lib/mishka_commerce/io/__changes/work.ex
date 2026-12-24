# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Changes.Work do
  @moduledoc """
  The work of the job `:work` of a run (`MishkaCommerce.Io.Running.go/1`), outside a transaction: each record has its own.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Io.Running

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_transaction(changeset, fn %{data: run} = changeset ->
      :ok = Running.go(run)
      changeset
    end)
  end
end
