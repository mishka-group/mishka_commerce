# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Area do
  @moduledoc """
  The pay area: payments, disputes, payouts and tax, over mishka_pay, which knows the providers.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Pay.{Hooks, TaxServices, Ways}
  alias MishkaCommerce.Settings
  alias MishkaCommerceWeb.Live.Admin.Dashboard.{PaymentProvider, Payments, Tax}

  @names ["admin:dashboard:commerce:payment"]
  @writers ["admin:dashboard:commerce:payment", "admin:api:commerce:payment"]

  @impl true
  def plugins do
    [
      Hooks.Credentials,
      Hooks.WebhookReceived,
      Hooks.WebhookAnswered,
      Hooks.EventProcess,
      Hooks.PaymentChanged,
      Hooks.PaymentsTile,
      Hooks.Needs,
      Ways.Card,
      Ways.PayPal,
      Ways.CashOnDelivery,
      Ways.BankTransfer,
      Ways.PayAtPickup,
      TaxServices.OfProvider
    ]
  end

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/payments", Payments.Index, :index},
      {:live, "/commerce/payments/:id", PaymentProvider.Index, :index},
      {:live, "/commerce/tax", Tax.Index, :index}
    ]
  end

  def routes(:api) do
    [
      {:post, "/webhooks/commerce/:provider/:tenant", MishkaCommerceWeb.WebhookController,
       :receive, private: %{accepts: :any}}
    ]
  end

  def routes(_type), do: []

  @impl true
  def samples, do: [MishkaCommerce.Pay.Samples]

  @impl true
  def menu do
    [
      %{
        key: "commerce.payments",
        label: gettext_noop("Payments"),
        path: "/admin/dashboard/commerce/payments",
        module: Payments.Index,
        parent: "commerce",
        order: 113,
        permissions: @names
      },
      %{
        key: "commerce.payment_provider",
        label: gettext_noop("One provider"),
        path: "/admin/dashboard/commerce/payments/:id",
        module: PaymentProvider.Index,
        parent: "commerce",
        nav: false,
        mark: "commerce.payments",
        permissions: @names
      },
      %{
        key: "commerce.tax",
        label: gettext_noop("Tax"),
        path: "/admin/dashboard/commerce/tax",
        module: Tax.Index,
        parent: "commerce.payments",
        order: 115,
        permissions: @names
      }
    ]
  end

  @impl true
  def settings do
    [
      switch(
        "pay.capture_when_sent",
        false,
        gettext_noop("Take the money when the order ships"),
        gettext_noop("Until then the amount is only held on the card.")
      ),
      switch(
        "pay.keep_card",
        true,
        gettext_noop("Let a signed-in buyer keep the card"),
        gettext_noop("Kept by the provider, never by the store.")
      ),
      switch(
        "pay.keep_stock_unpaid",
        true,
        gettext_noop("Keep the stock for an unpaid order for some days"),
        gettext_noop(
          "For a bank transfer and an order paid at pickup. After that the order is canceled and the stock goes back. How many days is a rule of the store."
        )
      ),
      switch(
        "pay.test_banner",
        true,
        gettext_noop("Show a banner on the shop in test mode"),
        gettext_noop("So nobody takes a test order for a real one.")
      ),
      switch(
        "pay.link_after_failure",
        true,
        gettext_noop("Send a payment link when a payment fails"),
        gettext_noop("An email with a link that works 24 hours.")
      ),
      switch(
        "pay.offer_others_after_failure",
        true,
        gettext_noop("Offer the other ways to pay on the same page"),
        gettext_noop("After a declined card the buyer sees the other ways first.")
      ),
      switch(
        "tax.in_prices",
        true,
        gettext_noop("Tax is inside the prices"),
        gettext_noop("The total does not grow at the checkout. Off: tax is added as a line.")
      ),
      switch(
        "tax.on_delivery",
        true,
        gettext_noop("Tax the delivery too"),
        gettext_noop("Delivery is taxed as the items are.")
      ),
      switch(
        "tax.beside_price",
        true,
        gettext_noop("Say it next to the price"),
        gettext_noop(~s("Tax included" or "Plus tax" under the price on the product page.))
      ),
      switch(
        "tax.ask_business",
        false,
        gettext_noop("Ask business buyers for their tax number"),
        gettext_noop("A field at the checkout for a company. It is printed on the invoice.")
      ),
      switch(
        "tax.free_for_marked",
        true,
        gettext_noop("Charge no tax to buyers marked \"no tax\""),
        gettext_noop("Off: every buyer pays the tax of their place.")
      )
    ]
  end

  defp switch(name, default, label, description) do
    Settings.define("commerce." <> name, :boolean,
      default: default,
      label: label,
      description: description,
      permission: @writers
    )
  end
end
