# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.AnyCourier do
  @moduledoc "A courier that does what a test says, for its own store (`MishkaCommerce.Test.Delivery.courier/2`)."

  use MishkaCommerce.Plugin.Carrier,
    key: "test.any_courier",
    label: "Any courier",
    summary: "Answers what a test says."

  alias MishkaCommerce.Events
  alias MishkaCommerce.Test.Desk

  @impl true
  def state(_site_id), do: :on

  @impl true
  def rates(%{site_id: site_id} = request),
    do: Desk.kept(site_id, Events.shipping_carriers()).(request)
end
