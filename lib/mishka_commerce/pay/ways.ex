# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Ways do
  @moduledoc """
  Commerce describes five ways to pay itself, each a plugin of `MishkaCommerce.Plugin.PayWay` a store may turn
  off: a card, PayPal, and the three a person of the store settles.
  """

  alias MishkaCommerce.Helpers.Shapes

  @doc "Whether what is sold is picked up (`true`), brought (`false`), or neither (`nil`). An order gives its delivery as data."
  @spec picked_up?(map()) :: boolean() | nil
  def picked_up?(%{delivery: %{} = delivery}), do: Shapes.at(delivery, :kind) == "pickup"

  def picked_up?(_nothing_is_sent), do: nil

  @at_the_door ["offline:cash_on_delivery", "offline:pay_at_pickup"]

  @doc "Whether the money of a way is handed over as the buyer gets the order: to the courier, or at the counter of a pickup."
  @spec at_the_door?(String.t()) :: boolean()
  def at_the_door?(key), do: key in @at_the_door

  @doc "Whether a way that needs a pickup, or something brought, goes with the sale. A seller who writes down how the money came knows best."
  @spec goes_with?(map(), boolean()) :: boolean()
  def goes_with?(%{by_seller: true}, _pickup?), do: true
  def goes_with?(sale, pickup?), do: picked_up?(sale) == pickup?
end

defmodule MishkaCommerce.Pay.Ways.Card do
  @moduledoc "A card, on Stripe's page, with the wallets a card brings there (Apple Pay, Google Pay)."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.PayWay,
    key: "card",
    label: gettext_noop("Card"),
    summary: gettext_noop("Every big card, and the wallet of the phone."),
    provider: "stripe",
    method: "card",
    priority: 10
end

defmodule MishkaCommerce.Pay.Ways.PayPal do
  @moduledoc "PayPal's own page, with the ways PayPal offers the buyer there."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.PayWay,
    key: "paypal",
    label: gettext_noop("PayPal"),
    summary: gettext_noop("The buyer signs in at PayPal and pays there."),
    provider: "paypal",
    icon: "coin",
    tone: :blue,
    priority: 20
end

defmodule MishkaCommerce.Pay.Ways.CashOnDelivery do
  @moduledoc "Cash given to the courier. A person of the store marks it paid."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.PayWay,
    key: "cash_on_delivery",
    label: gettext_noop("Cash on delivery"),
    held_label: gettext_noop("Cash"),
    summary: gettext_noop("The courier takes the money at the door."),
    provider: "offline",
    method: "cash_on_delivery",
    icon: "truck",
    tone: :ok,
    by_hand: true,
    buyer_text: gettext_noop("Pay the courier in cash when your parcel arrives."),
    priority: 30

  @impl true
  def fits?(sale, _site_id), do: MishkaCommerce.Pay.Ways.goes_with?(sale, false)
end

defmodule MishkaCommerce.Pay.Ways.BankTransfer do
  @moduledoc "A transfer to the store's bank account. A person of the store marks it paid."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.PayWay,
    key: "bank_transfer",
    label: gettext_noop("Bank transfer"),
    summary: gettext_noop("The buyer sends the money to your bank account."),
    provider: "offline",
    method: "bank_transfer",
    icon: "bank",
    tone: :ok,
    by_hand: true,
    buyer_text:
      gettext_noop(
        "Send the total to our bank account and write your order number in the message. We send your order when the money arrives."
      ),
    priority: 40
end

defmodule MishkaCommerce.Pay.Ways.PayAtPickup do
  @moduledoc "Paid at the counter when the order is picked up. A person of the store marks it paid."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.PayWay,
    key: "pay_at_pickup",
    label: gettext_noop("Pay at pickup"),
    summary: gettext_noop("The buyer pays at the counter when they pick the order up."),
    provider: "offline",
    method: "pay_at_pickup",
    icon: "store",
    tone: :ok,
    by_hand: true,
    buyer_text: gettext_noop("Pay at the counter when you pick your order up."),
    priority: 50

  @impl true
  def fits?(sale, _site_id), do: MishkaCommerce.Pay.Ways.goes_with?(sale, true)
end
