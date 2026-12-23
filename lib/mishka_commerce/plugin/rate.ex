# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Rate do
  @moduledoc """
  A way of a plugin's own to work the price of a delivery out, beside one price and a price by the cart. The seller
  picks it for a rate of a zone, and names the rate and says how long it takes as for any other.

      defmodule MyShop.ByItem do
        use MishkaCommerce.Plugin.Rate,
          key: "my_shop.by_item",
          label: "By the number of items",
          summary: "One amount for each item."

        @impl true
        def fields, do: MyShop.ByItem.Fields

        @impl true
        def words(%{"each" => each}, currency), do: "..."

        @impl true
        def price(%{"each" => each}, request), do: {:ok, Amount.of(request.currency, each * request.items)}
      end

  `use MishkaCommerce.Test.RateCase, plugin: MyShop.ByItem, data: %{...}` proves one.

  The form of a rate draws the guarded struct `fields/0` names and keeps its values. They hold no secret: a key belongs
  in the plugin's own settings.

  `price/2` is asked while a buyer waits, for each cart, in a process of its own with a limit. It answers an
  amount in the `currency` of the request, `:none` for a cart it does not take, or `{:needs, :postcode}` while the buyer has not said enough
  of the address. One that raises, is slow or answers anything else is left out for this buyer, the other rates stay, and
  nobody sees a price it did not say.

  It is asked for a buyer with no address too, for the store's own country and with `estimate: true`. The `weight_grams` of the
  request is nil when a product of the cart has no weight (`unweighed` counts them): answer `:none` when your price needs one. A request may
  gain fields, so match on those you read.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.Delivery.Request
  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    callback :fields, [], module() | nil,
      doc: "The guarded_struct of what a seller fills in, or nil for nothing."

    callback :words, [data :: map(), currency :: String.t()], String.t(),
      doc: "The price in a few words, for the seller's lists: \"$2.00 for each item\"."

    callback :price,
             [data :: map(), request :: Request.t()],
             {:ok, Money.t()} | :none | {:needs, :postcode | :address},
             doc:
               "What the delivery of this cart costs the buyer, in the currency of the request."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.shipping_rates()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
