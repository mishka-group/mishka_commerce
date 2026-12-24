# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Area do
  @moduledoc """
  The numbers area: the totals of a day, every number a page shares, what waits for a person, the cards of the Overview and the
  search of the top bar.
  """

  @behaviour MishkaCommerce.Area

  alias MishkaCommerce.Numbers.Hooks

  @impl true
  def plugins, do: [Hooks.TopbarNeeds, Hooks.TopbarSearch, Hooks.OverviewCards]
end
