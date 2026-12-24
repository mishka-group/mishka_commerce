# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Changes.Give do
  @moduledoc "Ends a run whose job failed for good, unless a person stopped it or it ended meanwhile."

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Io.Running

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.after_action(changeset, fn _changeset, run ->
      Running.give_up(run)
      {:ok, run}
    end)
  end
end
