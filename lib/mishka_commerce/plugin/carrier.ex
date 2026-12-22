# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Carrier do
  @moduledoc """
  A courier that says itself what a parcel costs, for each cart. A store that asks for it
  (`MishkaCommerce.Delivery.key/1`) shows the answers beside its own rates, in the zones it delivers to.

      defmodule MyShop.FastPost do
        use MishkaCommerce.Plugin.Carrier,
          key: "my_shop.fast_post",
          label: "Fast Post",
          summary: "Parcels in the whole country."

        @impl true
        def state(site_id), do: :on

        @impl true
        def rates(request) do
          {:ok, [%{service: "next_day", name: "Fast Post", takes: "1 day", price_minor: 900, currency: "USD"}]}
        end
      end

  `MishkaCommerce.Test.CarrierCase` proves one, against an answer it is given and never a real account.

  `rates/1` is asked while a buyer waits, in a process of its own with a limit, together with the others. A courier
  that is slow, raises, refuses or answers in another currency is left out for this buyer, and the others stay.
  Nothing is shown in its place: a price nobody gave is no price.

  Its keys are its own, one set for each store. What it is given is the buyer's country, postcode and the parcel, and
  it writes none of it down. Buying a label and following a parcel join this contract with the fulfilment.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.Delivery.Request
  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    callback :state, [site_id :: String.t()], :on | {:off, String.t()},
      doc: "Whether it can answer for the store now, or a sentence that says why not."

    callback :rates,
             [request :: Request.t()],
             {:ok, [map()]} | {:error, String.t()},
             doc:
               "What it offers for the cart: `service`, `name`, `takes`, `price_minor` and `currency` of each, none for a place it does not reach."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.shipping_carriers()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
