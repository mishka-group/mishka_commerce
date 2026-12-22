# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.AnyRate do
  @moduledoc "A rate that costs what a test says, for its own store (`MishkaCommerce.Test.Delivery.own_rate/4`)."

  use MishkaCommerce.Plugin.Rate,
    key: "test.any_rate",
    label: "Any rate",
    summary: "Costs what a test says."

  alias MishkaCommerce.Events
  alias MishkaCommerce.Test.Desk

  @impl true
  def fields, do: nil

  @impl true
  def words(_data, _currency), do: "What a test says"

  @impl true
  def price(_data, %{site_id: site_id} = request),
    do: Desk.kept(site_id, Events.shipping_rates()).(request)
end
