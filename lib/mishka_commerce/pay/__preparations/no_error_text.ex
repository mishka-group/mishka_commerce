# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Preparations.NoErrorText do
  @moduledoc """
  Takes the text of a failure out of what a read answers, also when the caller asked for it.
  """

  use Ash.Resource.Preparation

  @impl true
  def prepare(query, _opts, _context) do
    Ash.Query.after_action(query, fn _query, events ->
      {:ok, Enum.map(events, &Map.put(&1, :last_error, nil))}
    end)
  end
end
