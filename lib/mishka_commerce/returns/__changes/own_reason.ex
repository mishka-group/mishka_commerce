# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Changes.OwnReason do
  @moduledoc "Gives a reason the store writes a key no plugin can have."

  use Ash.Resource.Change

  alias Ash.Changeset

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.force_change_attribute(:key, "own:" <> Ash.UUIDv7.generate())
    |> Changeset.force_change_attribute(:own, true)
  end
end
