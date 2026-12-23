# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.AnyMap do
  @moduledoc "A map that says what a test says, for its own store (`MishkaCommerce.Test.Delivery.measured/2`). A store with none knows no distance."

  use MishkaCommerce.Plugin.Distance,
    key: "test.any_map",
    label: "Any map",
    summary: "Answers what a test says."

  alias MishkaCommerce.Events
  alias MishkaCommerce.Test.Desk

  @impl true
  def distance(%{site_id: site_id} = request, _unit),
    do: Desk.kept(site_id, Events.shipping_distances()).(request)
end
