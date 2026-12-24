# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Changes.Forget do
  @moduledoc "Clears what a try found, so the real run of the same file starts at its first row."

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Io.{Problem, Run}

  @impl true
  def change(changeset, _opts, _context) do
    counts = Run.counts() |> Map.new(&{&1, 0}) |> Map.delete(:rows)

    changeset
    |> Changeset.force_change_attributes(counts)
    |> Changeset.force_change_attributes(%{place: nil, step: :first, later: [], claim: nil})
    |> Changeset.force_change_attributes(%{
      why: nil,
      started_at: nil,
      ended_at: nil,
      beat_at: nil
    })
    |> Changeset.after_action(fn _changeset, %{id: id, site_id: site_id} = run ->
      Problem
      |> Ash.Query.filter(run_id == ^id)
      |> Ash.bulk_destroy!(:system_drop, %{}, tenant: site_id, authorize?: false)

      {:ok, run}
    end)
  end
end
