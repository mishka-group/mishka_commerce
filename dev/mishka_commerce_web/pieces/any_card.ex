# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Pieces.AnyCard do
  @moduledoc "Draws each sample card with the card component it is a sample of."

  use Phoenix.Component

  alias MishkaCommerce.Catalogue.Look
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.Templates.Cards

  @doc false
  def card(%{record: %{card: kind}} = assigns) do
    {module, entry} = sample(kind)
    module.card(%{assigns | entry: entry})
  end

  defp sample(:collection),
    do:
      {Cards.CollectionCard,
       %{
         name: "Winter mugs",
         other_name: "冬のマグ",
         pill: Design.pill(:ok, "By rule"),
         count: "18 products",
         note: "Everything tagged winter that is on the shelf now.",
         chips: ["In the menu"],
         tiles: [%{swatch: "#e2d6bf", icon: "cup"}, %{swatch: "#c9d6c0", icon: "bowl"}]
       }}

  defp sample(:provider),
    do:
      {Cards.ProviderCard,
       %{
         name: "Stripe",
         icon: "card",
         tone: :blue,
         state: :connected,
         sub: "Cards, Apple Pay, Google Pay",
         facts: [{"Paid this week", "$4,210"}, {"Fee", "2.9% + 30¢"}, {"Refunds", "2"}],
         account: "acct_1N…9dQ"
       }}

  defp sample(:provider_off),
    do:
      {Cards.ProviderCard,
       %{
         name: "PayPal",
         icon: "coin",
         state: :not_connected,
         sub: "A PayPal account",
         ready?: false
       }}

  defp sample(:plugin),
    do:
      {Cards.PluginCard,
       %{
         name: "Loyalty points",
         icon: "gift",
         tone: :warn,
         state: :on,
         about: "Points for every order, spent at the checkout.",
         by: "Mishka Group",
         version: "1.2.0",
         chips: ["Orders", "Customers"],
         locked: "Kept on by the owner of this install"
       }}

  defp sample(:zone),
    do:
      {Cards.ZoneCard,
       %{
         name: "Europe",
         look: tile("#72889c"),
         places: "27 countries · Austria, Belgium, France and 24 more",
         count: "2 rates",
         note: "1 offered",
         on?: true,
         blocked?: false,
         rates: [
           rate("standard", "Standard", "3 to 5 days", "$6.90", true),
           rate("express", "Express", "1 to 2 days", "$18.00", false)
         ]
       }}

  defp sample(:zone_empty),
    do:
      {Cards.ZoneCard,
       %{
         name: "Gulf",
         look: tile("#d2bb8c"),
         places: "6 countries",
         count: "No rate",
         note: "Nothing offered",
         on?: false,
         blocked?: true,
         rates: []
       }}

  defp sample(:carrier),
    do:
      {Cards.CarrierCard,
       %{name: "DHL Express", note: "38 parcels on their way", on_time: "96%", tone: :ok}}

  defp sample(:store),
    do:
      {Cards.StoreCard,
       %{
         name: "Kiln & Co.",
         swatch: "#fbf0e3",
         state: :open,
         chips: ["Main store"],
         host: "kiln.shop",
         about: "Ceramics",
         currency: "USD",
         facts: [
           %{label: "Sales this week", value: "$12,840", share: 72, note: "up 8%"},
           %{label: "Orders", value: "148"},
           %{label: "Waiting", value: "12"}
         ]
       }}

  defp tile(color),
    do: %Look{from: "option", color: color, ink: Look.ink(color), icon: "globe"}

  defp rate(id, name, days, price, on?) do
    %{
      id: id,
      name: name,
      days: days,
      price: price,
      on?: on?,
      pill: Design.pill((on? && :ok) || :mute, (on? && "Offered") || "Not offered"),
      switch: "Offer #{name} or not",
      edit: "Change #{name}"
    }
  end
end
