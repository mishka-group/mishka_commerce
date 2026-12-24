# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.OrdersOf do
  @moduledoc """
  The orders of one customer or with one product, as a card of their page: the table of the page Orders without its tabs, filters and
  ticks, and the numbers above it. Who may not read orders sees none of it.

      <OrdersOf.card user={@user} about={{:customer, @customer.id}} id="commerce-customer-orders" ... />
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Orders.{Order, Sold}
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.OrderMoves
  alias MishkaGervaz.Table.Web.Live

  @days 30

  attr(:id, :string, required: true)
  attr(:user, :map, required: true)
  attr(:about, :any, required: true, doc: "`{:customer, id}` or `{:bought, id}`")
  attr(:title, :string, required: true)
  attr(:new_for, :string, default: nil, doc: "the email a new order is made for")

  @doc "The card with the orders."
  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <Components.card
      :if={OrderMoves.may?(@user, :order)}
      title={@title}
      testid={@id <> "-card"}
    >
      <:tools :if={@new_for && OrderMoves.may?(@user, :order_place)}>
        <Components.action_button
          variant={:small}
          icon="plus"
          navigate={
            "/admin/dashboard/commerce/orders?" <> URI.encode_query(%{"new" => @new_for})
          }
          data-testid={@id <> "-new"}
        >
          {gettext("New order")}
        </Components.action_button>
      </:tools>
      <.live_component
        module={Live}
        id={@id}
        resource={Order}
        current_user={@user}
        fixed_filters={Map.new([@about])}
        url_sync={false}
      />
    </Components.card>
    """
  end

  @doc "The tiles of a customer: their orders, what they spent, an order of theirs and the last one. Nothing for who may not read orders."
  @spec of_customer(map(), map(), String.t()) :: [map()]
  def of_customer(%{id: id, site_id: site_id}, user, currency) do
    if OrderMoves.may?(user, :order),
      do: id |> Sold.to_buyer(currency, site_id) |> buyer_tiles(),
      else: []
  end

  defp buyer_tiles(sold) do
    [
      %{
        label: gettext("Orders"),
        value: Localized.number(sold.orders),
        icon: "receipt",
        testid: "commerce-customer-orders-count"
      },
      %{
        label: gettext("Spent"),
        value: Amount.words(sold.spent),
        note: gettext("Without what went back"),
        icon: "coin",
        tone: :ok
      },
      %{
        label: gettext("Usual order"),
        value: if(sold.average, do: Amount.words(sold.average), else: "–"),
        icon: "trend"
      },
      %{
        label: gettext("Last order"),
        value: if(sold.last_at, do: Localized.ago(sold.last_at), else: gettext("None yet")),
        icon: "clock",
        tone: :mute
      }
    ]
  end

  @doc "How much of a product was sold in the last days, for the card on its page, or nil for who may not read orders."
  @spec of_product(map(), map(), String.t()) :: Sold.of_product() | nil
  def of_product(%{id: id, site_id: site_id}, user, currency) do
    from = DateTime.add(DateTime.utc_now(), -@days, :day)
    if OrderMoves.may?(user, :order), do: Sold.of_product(id, currency, site_id, from)
  end

  attr(:sold, :map, required: true)

  @doc "The card Sales of a product."
  @spec sales(map()) :: Phoenix.LiveView.Rendered.t()
  def sales(assigns) do
    assigns = assign(assigns, :days, @days)

    ~H"""
    <Components.card
      title={gettext("Sales")}
      sub={
        gettext(
          ".input {$days :number}\n.match $days\none {{The last {$days} day}}\n* {{The last {$days} days}}",
          days: @days
        )
      }
      testid="commerce-product-sales"
    >
      <Components.facts lines>
        <:fact label={gettext("Sold")}>{Localized.number(@sold.units)}</:fact>
        <:fact label={gettext("Orders with it")}>{Localized.number(@sold.orders)}</:fact>
        <:fact label={gettext("Sales")}>{Amount.words(@sold.sales)}</:fact>
      </Components.facts>
    </Components.card>
    """
  end
end
