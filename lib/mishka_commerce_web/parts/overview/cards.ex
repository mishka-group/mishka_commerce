# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Cards do
  @moduledoc """
  Every card of the Overview as a widget of its board (`MishkaCmsCore.Dashboard.Board`): Commerce's own, and one for each part
  that a plugin draws at `commerce:overview:cards` (`MishkaCommerce.Slot`).

  A card names who may see it, the lenses it is under, and the areas of the store's news (`MishkaCommerce.Topics`) that make its
  numbers old. The page hears those areas once for all of its cards (`told/1`), so a rush of orders reads a card once in five
  seconds and not once for each of them.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  import Phoenix.Component, only: [update: 3]
  import Phoenix.LiveView, only: [attach_hook: 4]

  alias MishkaCmsCore.Dashboard.{Board, Widget}
  alias MishkaCommerce.{Events, Permissions}
  alias MishkaCommerce.Numbers.Span
  alias MishkaCommerceWeb.Parts.Overview
  alias MishkaCommerceWeb.Slots
  alias Phoenix.Socket.Broadcast

  @layout "commerce.overview"
  @needs "commerce_needs"
  @chart "commerce_doing"
  @area "commerce:overview:area:"
  @card "commerce:overview:card:"
  @all ~w(selling shipping money)

  @own [
    %{
      id: "commerce_stores",
      title: gettext_noop("Your stores"),
      description: gettext_noop("What each store of this install sold."),
      icon: "hero-building-storefront",
      component: Overview.Stores,
      size: 6,
      area: :order,
      lenses: @all,
      hears: ~w(orders store)
    },
    %{
      id: "commerce_today",
      title: gettext_noop("Today, live"),
      description: gettext_noop("The sales of today hour by hour, and the goal of the month."),
      icon: "hero-bolt",
      component: Overview.Today,
      variant: :panel,
      size: 6,
      area: :order,
      lenses: @all,
      hears: ~w(orders store)
    },
    %{
      id: @chart,
      title: gettext_noop("How the shop is doing"),
      description: gettext_noop("Sales and orders day by day, against the days before."),
      icon: "hero-chart-bar",
      component: Overview.Doing,
      size: 4,
      area: :order,
      lenses: ~w(selling money),
      hears: ~w(orders)
    },
    %{
      id: @needs,
      title: gettext_noop("Needs you"),
      description: gettext_noop("What waits for a person."),
      icon: "hero-bell-alert",
      component: Overview.Waiting,
      size: 2,
      area: nil,
      lenses: @all,
      hears: ~w(orders payments stock store plugins products)
    },
    %{
      id: "commerce_money",
      title: gettext_noop("Where the money goes"),
      description: gettext_noop("What buyers paid for, and what went back to them."),
      icon: "hero-banknotes",
      component: Overview.Earned,
      size: 4,
      area: :payout,
      lenses: ~w(money),
      hears: ~w(orders)
    },
    %{
      id: "commerce_ways",
      title: gettext_noop("How buyers paid"),
      description: gettext_noop("The share of each way to pay."),
      icon: "hero-credit-card",
      component: Overview.Paid,
      size: 2,
      area: :payment,
      lenses: ~w(money),
      hears: ~w(orders payments)
    },
    %{
      id: "commerce_stages",
      title: gettext_noop("From paid to delivered"),
      description: gettext_noop("How many orders wait at each stage."),
      icon: "hero-truck",
      component: Overview.Stages,
      size: 4,
      area: :order,
      lenses: ~w(shipping),
      hears: ~w(orders)
    },
    %{
      id: "commerce_places",
      title: gettext_noop("Where the parcels go"),
      description: gettext_noop("The countries with the most orders."),
      icon: "hero-globe-alt",
      component: Overview.Places,
      size: 2,
      area: :order,
      lenses: ~w(shipping),
      hears: ~w(orders)
    },
    %{
      id: "commerce_latest",
      title: gettext_noop("Orders as they come in"),
      description: gettext_noop("The orders that came last."),
      icon: "hero-inbox-arrow-down",
      component: Overview.Latest,
      size: 4,
      area: :order,
      lenses: ~w(selling shipping),
      hears: ~w(orders)
    },
    %{
      id: "commerce_stock",
      title: gettext_noop("Stock watch"),
      description: gettext_noop("What is sold out or runs low."),
      icon: "hero-cube",
      component: Overview.Short,
      size: 2,
      area: :stock,
      lenses: ~w(selling shipping),
      hears: ~w(stock products orders)
    },
    %{
      id: "commerce_times",
      title: gettext_noop("When buyers order"),
      description: gettext_noop("The hours of the week with the most orders."),
      icon: "hero-clock",
      component: Overview.Times,
      size: 4,
      area: :order,
      lenses: ~w(selling),
      hears: ~w(orders)
    },
    %{
      id: "commerce_best",
      title: gettext_noop("Best sellers"),
      description: gettext_noop("The products with the most units sold."),
      icon: "hero-star",
      component: Overview.Best,
      size: 2,
      area: :order,
      lenses: ~w(selling),
      hears: ~w(orders)
    },
    %{
      id: "commerce_buyers",
      title: gettext_noop("Buyers"),
      description: gettext_noop("How many come back, and who bought the most."),
      icon: "hero-users",
      component: Overview.Buyers,
      size: 2,
      area: :customer,
      lenses: ~w(selling),
      hears: ~w(orders customers)
    },
    %{
      id: "commerce_codes",
      title: gettext_noop("Discounts"),
      description: gettext_noop("The discounts used most, and what they gave away."),
      icon: "hero-tag",
      component: Overview.Codes,
      size: 2,
      area: :discount,
      lenses: ~w(selling money),
      hears: ~w(orders discounts)
    },
    %{
      id: "commerce_searches",
      title: gettext_noop("What buyers search for"),
      description: gettext_noop("The words typed in the search of the shop."),
      icon: "hero-magnifying-glass",
      component: Overview.Searches,
      size: 2,
      area: :storefront,
      lenses: ~w(selling),
      hears: []
    }
  ]

  @doc "Commerce's own cards, in the order they first stand in."
  @spec own() :: [Widget.t()]
  def own do
    for {card, index} <- Enum.with_index(@own) do
      build(%{
        id: card.id,
        title: card.title,
        description: card.description,
        icon: card.icon,
        component: {card.component, :render},
        size: card.size,
        variant: Map.get(card, :variant, :card),
        priority: index * 10,
        permission: card.area && Permissions.names(card.area),
        category: "commerce",
        lenses: card.lenses,
        pubsub: [@card <> card.id | Enum.map(card.hears, &(@area <> &1))]
      })
    end
  end

  @doc "The areas of the news any card lives by."
  @spec areas() :: [String.t()]
  def areas, do: @own |> Enum.flat_map(& &1.hears) |> Enum.uniq()

  @doc "Mounts it from the page's `mount/3`. The person's store and permissions choose the cards, so it needs `@current_user`."
  @spec attach(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def attach(%{assigns: %{current_user: user}} = socket) do
    socket
    |> attach_hook(:commerce_overview_span, :handle_params, &span/3)
    |> Board.attach(
      event: Events.overview_cards(),
      layout: @layout,
      context: %{span: nil},
      always: [@needs],
      lenses: [
        {"selling", gettext("Selling")},
        {"shipping", gettext("Shipping")},
        {"money", gettext("Money")}
      ]
    )
    |> update(:board, &here(&1, user))
  end

  @doc "Asks the plugins again which cards they draw, as when one was turned on or off."
  @spec here(map(), map()) :: map()
  def here(%{all: all, layout: layout} = board, user) do
    cards =
      (Enum.filter(all, &of_page?(&1, user)) ++ plugged(user))
      |> Enum.uniq_by(& &1.id)
      |> Enum.sort_by(&{&1.priority, &1.id})

    %{
      board
      | all: cards,
        widgets: Widget.arrange(cards, layout),
        available: Widget.available(cards, layout)
    }
  end

  defp of_page?(%{id: "commerce_stores"}, %{site_id: site_id}), do: is_nil(site_id)
  defp of_page?(%{component: {Overview.Plugged, _render}}, _user), do: false
  defp of_page?(_card, _user), do: true

  defp plugged(user) do
    for part <- Slots.parts(Events.overview_cards(), user) do
      build(%{
        id: part.key,
        title: part.label,
        component: {Overview.Plugged, :render},
        size: 2,
        priority: part.order,
        permission: part.permissions,
        category: "commerce",
        lenses: @all
      })
    end
  end

  defp build(card) do
    {:ok, widget} = Widget.builder(card)
    widget
  end

  defp span(params, _uri, socket) do
    name = if params["range"] in Span.names(), do: params["range"]

    case socket.assigns.board do
      %{context: %{span: ^name}} ->
        {:cont, socket}

      %{data: data} ->
        if is_map_key(data, @chart), do: again(@chart)
        {:cont, update(socket, :board, &%{&1 | context: %{span: name}})}
    end
  end

  @doc "One card alone, as for \"Try again\". What it shows stays until the new numbers come."
  @spec again(String.t()) :: :ok
  def again(id), do: hear(@card <> id)

  @doc "Reads the numbers of those cards again that a change in this part of the shop made old."
  @spec told(String.t()) :: :ok
  def told(area), do: hear(@area <> area)

  defp hear(topic) do
    send(self(), %Broadcast{topic: topic, event: "again", payload: %{}})
    :ok
  end

  @doc """
  The board with the cards of a stage of the page: every one of the person's (`:numbers`), what waits for them alone before the
  first order (`:start`), or none while the site is no store yet (`:install`).
  """
  @spec seat(map(), :numbers | :start | :install) :: map()
  def seat(%{all: all, layout: layout} = board, stage),
    do: %{board | widgets: all |> Widget.arrange(layout) |> Enum.filter(&stands?(&1, stage))}

  defp stands?(_card, :numbers), do: true
  defp stands?(%{id: id}, :start), do: id == @needs
  defp stands?(_card, :install), do: false

  @doc "The address of the page with the chart over `span`, and everything else of it as it is."
  @spec path(map(), String.t()) :: String.t()
  def path(%{address: %URI{path: path, query: query}}, span) do
    others =
      for {key, value} <- URI.query_decoder(query || ""), key != "range", do: {key, value}

    path <> "?" <> URI.encode_query(others ++ [{"range", span}])
  end
end
