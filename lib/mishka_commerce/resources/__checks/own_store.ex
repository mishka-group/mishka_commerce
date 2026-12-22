# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Checks.OwnStore do
  @moduledoc """
  Whether an action is run for the actor's own store. A generic action has no rows a filter could be asked of, so the
  fence of the area's policies (`site_id == ^actor(:site_id)`) is this for one.
  """

  use Ash.Policy.SimpleCheck

  @impl true
  def describe(_opts), do: "the action is run for the actor's store"

  @impl true
  def match?(%{site_id: site_id}, %{subject: %{tenant: site_id}}, _opts), do: is_binary(site_id)
  def match?(_actor, _context, _opts), do: false
end
