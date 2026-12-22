# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.Refreshed do
  @moduledoc """
  Keeps who is in a segment (`MishkaCommerce.Buyers.Segments.refresh/1`) once the segment's own save is done, so
  a listener that hears of it reads what is written.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.Segments

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.force_change_attribute(:filled_at, DateTime.utc_now())
    |> Changeset.after_transaction(fn
      %{data: before}, {:ok, segment} ->
        _changed = Segments.refresh(%{segment | filled_at: before.filled_at})
        {:ok, segment}

      _changeset, failed ->
        failed
    end)
  end
end
