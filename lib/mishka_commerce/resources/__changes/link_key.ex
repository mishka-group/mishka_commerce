# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Changes.LinkKey do
  @moduledoc "Gives a new row the random `key` that the links of an email carry. A row that is there keeps its own."

  use Ash.Resource.Change

  @impl true
  def change(changeset, _opts, _context) do
    key = 32 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
    Ash.Changeset.force_change_attribute(changeset, :key, key)
  end
end
