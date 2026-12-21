# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Checks.Master do
  @moduledoc """
  Whether the actor is a master of the install (`MishkaCmsCore.Accounts.AdminSite.master?/1`), one
  looking at a single store too. Never asked as `site_id == nil`, which a master with a store picked
  does not have.
  """

  use Ash.Policy.SimpleCheck

  alias MishkaCmsCore.Accounts.AdminSite

  @impl true
  def describe(_opts), do: "actor is a master"

  @impl true
  def match?(actor, _context, _opts), do: AdminSite.master?(actor)
end
