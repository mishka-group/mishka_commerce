# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Changes.ForgetField do
  @moduledoc "Takes the value under the argument `key` out of `custom`, as the row has it now (`MishkaCommerce.Custom.Changes.ClearField`)."

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Custom.Helpers.Held

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_action(changeset, fn changeset ->
      %{data: %{custom: custom}} = changeset = Held.now(changeset)
      key = Changeset.get_argument(changeset, :key)
      Changeset.force_change_attribute(changeset, :custom, Map.delete(custom, key))
    end)
  end
end
