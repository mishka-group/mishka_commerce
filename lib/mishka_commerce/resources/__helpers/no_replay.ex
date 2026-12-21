# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Helpers.NoReplay do
  @moduledoc """
  `MishkaCommerce.EventLog` is a history a person reads, not a source the rows are built from again, so
  a replay is refused before it deletes anything.
  """

  @behaviour AshEvents.ClearRecordsForReplay

  @impl true
  def clear_records!(_query),
    do: raise(ArgumentError, "MishkaCommerce.EventLog is a history and is never replayed")
end
