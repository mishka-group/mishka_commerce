# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Changes.GoesOn do
  @moduledoc "Goes on with the money of a return after the commit of the job's own row, since a provider is asked."

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Returns.Settling

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_transaction(changeset, fn %{data: return} = changeset ->
      _said_on_the_return = Settling.resume(return)
      changeset
    end)
  end
end
