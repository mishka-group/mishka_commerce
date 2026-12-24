# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Thanks do
  @moduledoc """
  What the page after an order shows: the last order of who looks, found by their session or their account. There is no id in its address, so an
  address somebody copied shows another browser nothing.

  | State | |
  |---|---|
  | `:placed` | the order is written, and its money there or on its way by hand |
  | `:owed` | the order is written and waits for money the buyer still has to send |
  | `:waiting` | the buyer was at the page of a provider that did not say yet how it went |
  | `:elsewhere` | this visitor has no order here |
  """

  use GuardedStruct

  alias MishkaCommerce.Carts.{Rows, Who}
  alias MishkaCommerce.Mail.LinkSource
  alias MishkaCommerce.Storefront.{Address, Visitor}

  guardedstruct do
    field :state, atom(),
      enforce: true,
      derives: "validate(enum=Atom[placed::owed::waiting::elsewhere])"

    field :number, String.t(), doc: "What the order is called."
    field :order, struct(), doc: "`MishkaCommerce.Mail.LinkSource`, for the block of its lines."
    field :shop_href, String.t()
  end

  @doc "What `who` is thanked for, nil for nobody the server knows."
  @spec of(Who.t() | nil, Visitor.t()) :: t()
  def of(who, %Visitor{} = visitor) do
    shop = Address.page(visitor, "commerce:shop")

    case Rows.done(who) do
      nil -> struct!(__MODULE__, state: :elsewhere, shop_href: shop)
      %{order: nil} -> struct!(__MODULE__, state: :waiting, shop_href: shop)
      %{order: order} -> bought(order, visitor, shop)
    end
  end

  defp bought(%{id: id, site_id: site_id}, visitor, shop) do
    order = MishkaCommerce.get_order!(id, tenant: site_id, authorize?: false, load: [:lines])
    shown = LinkSource.bought(order, visitor.language)

    struct!(__MODULE__,
      state: if(shown.owed?, do: :owed, else: :placed),
      number: order.number,
      order: shown,
      shop_href: shop
    )
  end
end
