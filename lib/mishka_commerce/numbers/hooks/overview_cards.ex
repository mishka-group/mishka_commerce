# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Hooks.OverviewCards do
  @moduledoc "Commerce's own cards on the board of the Overview (`MishkaCommerceWeb.Parts.Overview.Cards`)."

  use MishkaInstaller.Event.Hook,
    event: MishkaCommerce.Events.overview_cards(),
    initial: %{priority: 10}

  alias MishkaCommerceWeb.Parts.Overview.Cards

  @impl true
  def call(%{widgets: widgets} = data), do: {:reply, %{data | widgets: widgets ++ Cards.own()}}
  def call(data), do: {:reply, data}
end
