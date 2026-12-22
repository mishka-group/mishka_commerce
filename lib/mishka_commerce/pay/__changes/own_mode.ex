# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.OwnMode do
  @moduledoc """
  A provider that needs no keys (`MishkaCommerce.Pay.Keys.needed?/1`), such as cash on delivery, has no test
  mode: its connection is live, unless the caller asked for a mode, which `ReadyKeys` then answers.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Pay.Keys

  @impl true
  def change(changeset, _opts, _context) do
    provider = Changeset.get_attribute(changeset, :provider)

    case is_binary(provider) and asked?(changeset) == false and
           not Keys.needed?(provider) do
      true -> Changeset.force_change_attribute(changeset, :mode, :live)
      false -> changeset
    end
  end

  # Not `changing_attribute?/2`: the resource's own default is a change too, and nobody asked for it.
  defp asked?(%{params: params}), do: Map.has_key?(params, :mode) or Map.has_key?(params, "mode")
end
