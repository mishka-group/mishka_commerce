# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.FillSoon do
  @moduledoc "Has the members of a new segment written down by a job, right after it is saved."

  use Ash.Resource.Change

  alias Ash.Changeset

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.after_action(changeset, fn _changeset, segment ->
      AshOban.run_trigger(segment, :refresh, tenant: segment.site_id)
      {:ok, segment}
    end)
  end
end
