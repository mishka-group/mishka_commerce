# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Changes.StopKey do
  @moduledoc "Gives a request the random key that the link in its email stops it with."

  use Ash.Resource.Change

  @impl true
  def change(changeset, _opts, _context) do
    key = 32 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
    Ash.Changeset.force_change_attribute(changeset, :stop_key, key)
  end
end
