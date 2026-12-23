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
        def rates(%{postcode: nil}), do: {:needs, :postcode}

        def rates(request) do
          {:ok, [%{service: "next_day", name: "Fast Post", takes: "1 day", price: Amount.of(request.currency, 9), ref: "q_81"}]}
        end
      end

  `MishkaCommerce.Test.CarrierCase` proves one, against an answer it is given and never a real account.

  ## What it is given

  A `MishkaCommerce.Delivery.Request`: the address, the weight with the box, the size of the box, where it is sent from, and
  the lines. It writes none of it down. It is asked only for a buyer who said a country, and only when every product of the
  cart has a weight, so `weight_grams` is never half of one. A request may gain fields, so match on those you read.

  ## What it answers

  `rates/1` is asked while a buyer waits, in a process of its own with a limit, together with the others, and again as the
  buyer presses the button. Each offer is read by `MishkaCommerce.Plugin.Carrier.Offer`, with names of atoms or of text, as decoded
  JSON has them. A courier that is slow, raises, refuses, answers in another currency or has one wrong offer is left out for
  this buyer with the reason, and the others stay. Nothing is shown in its place: a price nobody gave is no price.

  A courier that needs more of the address answers `{:needs, :postcode}` or `{:needs, :address}`.

  Lockers, a partner's counter and a bike courier are couriers too: `needs_label: false` for one that takes no label, and a
  `place` for one the buyer walks to. Both are kept with the order.

  ## Its keys and its state

  Its keys are its own, one set for each store. `state/1` is asked as the Shipping page is drawn and before each price, so it
  answers from what the plugin keeps, such as whether it has a key, and calls nobody. Buying a label and following a parcel
  join this contract with the fulfilment.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.Delivery.Request
  alias MishkaCommerce.{Events, Plugin}

  defmodule Offer do
    @moduledoc """
    One way a courier takes a parcel, and what it costs, as `c:MishkaCommerce.Plugin.Carrier.rates/1` answers it.

        Offer.builder(%{"service" => "air", "name" => "By air", "price" => %{"amount" => "19.00", "currency" => "USD"}})
    """

    use GuardedStruct

    alias MishkaPay.Money, as: PayMoney

    guardedstruct do
      field :service, String.t(),
        enforce: true,
        derives: "sanitize(trim) validate(string, not_empty, max_len=60)",
        doc: "The courier's own word for it, one of a kind in the answer."

      field :name, String.t(),
        enforce: true,
        derives: "sanitize(trim) validate(string, not_empty, max_len=80)",
        doc: "What the buyer reads."

      field :takes, String.t(),
        default: "",
        derives: "sanitize(trim) validate(string, max_len=80)",
        doc: "How long it takes, in words."

      field :price, Money.t(),
        enforce: true,
        validator: {__MODULE__, :priced},
        doc:
          "What the buyer pays, in the currency of the store. An amount, or the map JSON gives."

      field :ref, String.t(),
        derives: "validate(optional=[string, max_len=200])",
        doc: "What the courier calls this price, to buy the label at it."

      field :valid_until, DateTime.t(),
        validator: {__MODULE__, :moment},
        doc: "Till when it holds the price, a `DateTime` or ISO 8601 text."

      field :needs_label, boolean(),
        default: true,
        derives: "validate(boolean)",
        doc: "Whether the store sticks a label of the courier on the parcel."

      sub_field :place, struct() do
        field :name, String.t(),
          enforce: true,
          derives: "validate(string, not_empty, max_len=200)"

        field :address, String.t(), derives: "validate(optional=[string, max_len=400])"
        field :hours, String.t(), derives: "validate(optional=[string, max_len=400])"
      end

      dynamic_field :custom
    end

    @fields ~w(service name takes price ref valid_until needs_label place custom)a

    @doc false
    def priced(field, nil), do: {:error, field, "is no amount"}
    def priced(field, price), do: PayMoney.field(field, price)

    @doc false
    def moment(field, nil), do: {:ok, field, nil}
    def moment(field, %DateTime{} = moment), do: {:ok, field, moment}

    def moment(field, text) when is_binary(text) do
      case DateTime.from_iso8601(text) do
        {:ok, moment, _offset} -> {:ok, field, moment}
        {:error, _why} -> moment(field, :no_moment)
      end
    end

    def moment(field, _no_moment), do: {:error, field, "is no moment"}

    @doc "The name of the first field that is wrong in an answer, one of the contract's, or nil when none is named."
    @spec wrong(term()) :: String.t() | nil
    def wrong(errors) do
      names = errors |> List.wrap() |> Enum.flat_map(&named/1)
      Enum.find_value(@fields, &(&1 in names && to_string(&1)))
    end

    defp named(%{fields: fields}) when is_list(fields), do: fields
    defp named(%{field: field}), do: [field]
    defp named(_unnamed), do: []
  end

  guardedstruct using: {__MODULE__, :joins} do
    callback :state, [site_id :: String.t()], :on | {:off, String.t()},
      doc:
        "Whether it can answer for the store now, or a sentence that says why not. It asks nobody."

    callback :rates,
             [request :: Request.t()],
             {:ok, [map()]} | {:needs, :postcode | :address} | {:error, String.t()},
             doc:
               "What it offers for the cart, each a `MishkaCommerce.Plugin.Carrier.Offer`, none for a place it does not reach."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.shipping_carriers()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
