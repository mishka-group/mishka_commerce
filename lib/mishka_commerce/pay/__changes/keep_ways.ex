# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.KeepWays do
  @moduledoc """
  Once a provider is connected, the store has a row for each way to pay it brings
  (`MishkaCommerce.Pay.Way`), offered, after the ones it has. A way the store had before keeps its place and
  its switch.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Pay.Way

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.after_action(changeset, fn _changeset, connection ->
      with :ok <- Way.keep(connection.provider, connection.site_id), do: {:ok, connection}
    end)
  end
end
