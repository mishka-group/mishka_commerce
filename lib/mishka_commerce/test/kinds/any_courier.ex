# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.AnyCourier do
  @moduledoc """
  A courier that does what a test says, for its own store (`MishkaCommerce.Test.Delivery.courier/2`). The function of the test is given a request for the prices of a cart, and
  for a parcel `{:label, wanted}`, `{:paper, parcel}`, `{:scans, parcel}` or `{:hear, parcel, message}`.
  """

  use MishkaCommerce.Plugin.Carrier,
    key: "test.any_courier",
    label: "Any courier",
    summary: "Answers what a test says."

  alias MishkaCommerce.Events
  alias MishkaCommerce.Test.Desk

  @impl true
  def state(_site_id), do: :on

  @impl true
  def rates(%{site_id: site_id} = request), do: said(site_id, request)

  @impl true
  def label(%{request: %{site_id: site_id}} = wanted), do: said(site_id, {:label, wanted})

  @impl true
  def paper(%{site_id: site_id} = parcel), do: said(site_id, {:paper, parcel})

  @impl true
  def scans(%{site_id: site_id} = parcel), do: said(site_id, {:scans, parcel})

  @impl true
  def page(number), do: "https://courier.example/" <> URI.encode(number)

  @impl true
  def hear(%{site_id: site_id} = parcel, message), do: said(site_id, {:hear, parcel, message})

  defp said(site_id, asked), do: Desk.kept(site_id, Events.shipping_carriers()).(asked)
end
