# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.OwnMode do
  @moduledoc """
  A provider that needs no keys (`MishkaCommerce.Pay.Keys.needed?/1`), such as cash on delivery, has no test
  mode: its connection is live, unless the caller asked for a mode, which `ReadyKeys` then answers.

  What the caller asked for is read off the params: the resource's own default is a change of the attribute too, and
  nobody asked for it.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Pay.Keys

  @impl true
  def change(changeset, _opts, _context) do
    provider = Changeset.get_attribute(changeset, :provider)

    if is_binary(provider) and not asked?(changeset) and not Keys.needed?(provider),
      do: Changeset.force_change_attribute(changeset, :mode, :live),
      else: changeset
  end

  defp asked?(%{params: params}), do: Map.has_key?(params, :mode) or Map.has_key?(params, "mode")
end
