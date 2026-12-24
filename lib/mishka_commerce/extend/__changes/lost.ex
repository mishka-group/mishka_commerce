# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Changes.Lost do
  @moduledoc """
  Says that a `MishkaCommerce.Extend.Happening` was given up, in the log and as `[:mishka_cms, :commerce_told, :lost]` with
  `%{site_id:, event:}`: which event, and nothing of the record.
  """

  use Ash.Resource.Change

  require Logger

  alias Ash.Changeset

  @lost [:mishka_cms, :commerce_told, :lost]

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.after_action(changeset, fn _changeset, %{event: event, site_id: site_id} = lost ->
      Logger.error("[MishkaCommerce] #{event} could not be told and was given up: #{lost.id}")
      :telemetry.execute(@lost, %{count: 1}, %{site_id: site_id, event: event})
      {:ok, lost}
    end)
  end
end
