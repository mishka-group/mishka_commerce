# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Answer do
  @moduledoc """
  What a cart may choose, and what each costs (`MishkaCommerce.Delivery.offers/2`).

  `status` is `:offered` when there is something to pick, and otherwise the reason there is not:

    * `:no_zone`: the store does not deliver to the country;
    * `:zone_paused`: it does, and paused the zone;
    * `:no_rate`: the zone has no rate for this cart;
    * `:nothing_to_send`: nothing of the cart goes in a parcel, so there is nothing to choose.

  `offers` come in the order a buyer sees them, and the first is picked. An offer whose `depends_on` is set was given to a
  buyer whose postcode or distance is not known yet, and is asked again once it is. An offer of an
  `estimate` says so itself, except a pickup, which needs no address. Neither kind can be chosen
  (`MishkaCommerce.Delivery.choose/3`).

  `left_out` is what is not offered to this cart, for the seller's eyes, and `why`:

  | | |
  |---|---|
  | `:no_weight` | its price goes by the weight, and `unweighed` items of the cart have none |
  | `:needs_address` | it cannot say a price before it knows where the parcel goes |
  | `:outside`, `:not_measured` | the address is too far for local delivery, or nothing says how far it is |
  | `:below_smallest` | the cart is under the `smallest` order local delivery starts from |
  | `:off`, `:refused` | its plugin is off or not connected, or it does not take this parcel |
  | `:slow`, `:failed` | it did not answer in time, or raised. Asking again may help |
  | `:wrong_answer` | what it said is no price. `detail` names the part that was wrong |
  """

  use GuardedStruct

  alias MishkaCommerce.Delivery.Helpers.WholeNumbers
  alias MishkaCommerce.Helpers.Shapes

  guardedstruct authorized_fields: true do
    field :site_id, String.t(), enforce: true, derives: "validate(string)"
    field :currency, String.t(), enforce: true, derives: "validate(string)"
    field :country, String.t(), derives: "validate(optional=[string])"
    field :estimate, boolean(), default: false, doc: "Whether nobody said where it goes."

    field :unweighed, integer(),
      default: 0,
      derives: "validate(integer, min_len=0)",
      doc: "How many items of the cart have no weight, so no price that goes by it is offered."

    field :asks_postcode, boolean(),
      default: false,
      derives: "validate(boolean)",
      doc: "Whether something here goes by the postcode, so a buyer is asked for it first."

    field :status, atom(),
      enforce: true,
      derives: "validate(enum=Atom[offered::no_zone::zone_paused::no_rate::nothing_to_send])"

    sub_field :zone, struct() do
      field :id, String.t(), enforce: true
      field :name, String.t(), enforce: true
    end

    sub_field :offers, list(struct()), structs: true, authorized_fields: true, default: [] do
      field :key, String.t(),
        enforce: true,
        derives: "validate(not_nil_value, string, not_empty, max_len=130)",
        doc:
          "What the cart keeps: `rate:<id>`, `local`, `pickup:<id>` or `carrier:<key>:<service>`."

      field :kind, atom(),
        enforce: true,
        derives: "validate(enum=Atom[rate::carrier::local::pickup])"

      field :name, String.t(),
        enforce: true,
        derives: "sanitize(trim) validate(not_nil_value, string, not_empty, max_len=80)"

      field :takes, String.t(),
        default: "",
        derives: "sanitize(trim) validate(not_nil_value, string, max_len=80)",
        doc: "How long it takes, in words."

      field :carrier, String.t(), derives: "validate(optional=[string, max_len=80])"

      field :price, Money.t(),
        enforce: true,
        derives: "validate(not_nil_value)",
        validator: {MishkaPay.Money, :field}

      field :price_minor, integer(),
        doc: "The price as the orders still read it, a whole number of the smallest unit."

      field :zone_id, String.t(), derives: "validate(optional=[uuid])"
      field :zone_name, String.t(), derives: "validate(optional=[string, max_len=200])"

      field :needs_label, boolean(),
        default: true,
        derives: "validate(boolean)",
        doc:
          "Whether a courier takes a parcel with a label: not for pickup and the store's own van."

      field :pickup_point_id, String.t(), derives: "validate(optional=[uuid])"

      sub_field :place, struct(), authorized_fields: true do
        field :name, String.t(), derives: "validate(optional=[string, max_len=200])"
        field :address, String.t(), derives: "validate(optional=[string, max_len=400])"
        field :hours, String.t(), derives: "validate(optional=[string, max_len=400])"
      end

      field :ref, String.t(),
        derives: "validate(optional=[string, max_len=200])",
        doc: "What the courier calls the price it gave."

      field :valid_until, DateTime.t(), doc: "Till when the courier holds the price."
      dynamic_field :custom
      field :depends_on, atom(), derives: "validate(enum=Atom[postcode::distance])"

      field :estimate, boolean(),
        default: false,
        derives: "validate(boolean)",
        doc: "Whether nobody said where it goes, so the price is a guess."
    end

    sub_field :left_out, list(struct()), structs: true, authorized_fields: true, default: [] do
      field :key, String.t(),
        derives: "validate(optional=[string])",
        doc: "What its offers' keys begin with."

      field :name, String.t(), enforce: true, derives: "validate(string)"

      field :why, atom(),
        enforce: true,
        derives:
          "validate(enum=Atom[none::failed::slow::wrong_answer::off::refused::below_smallest::outside::no_weight::needs_address::not_measured])"

      field :smallest, Money.t(),
        validator: {MishkaPay.Money, :field},
        doc: "The smallest order, when the cart is below it."

      field :detail, String.t(),
        derives: "validate(optional=[string, max_len=80])",
        doc: "Which part of a courier's answer was wrong."
    end
  end

  @typedoc "Why something is not offered to a cart. `:none` is a plugin that has nothing for it, which is not listed."
  @type why ::
          :none
          | :failed
          | :slow
          | :wrong_answer
          | :off
          | :refused
          | :below_smallest
          | :outside
          | :no_weight
          | :needs_address
          | :not_measured

  @doc "The offer `key` of the answer."
  @spec fetch(t(), String.t()) :: {:ok, struct()} | :error
  def fetch(%__MODULE__{offers: offers}, key) do
    case Enum.find(offers, &(&1.key == key)) do
      nil -> :error
      offer -> {:ok, offer}
    end
  end

  @doc "Why the offer `key` is not in the answer, or nil when nothing is known of it."
  @spec missing(t(), String.t()) :: struct() | nil
  def missing(%__MODULE__{left_out: left_out}, key) do
    Enum.find(left_out, fn %{key: own} ->
      is_binary(own) and (key == own or String.starts_with?(key, own <> ":"))
    end)
  end

  @doc """
  A picked offer as a cart's snapshot keeps it (`MishkaCommerce.Carts.Snapshot`), for ever: a rate that is renamed, a
  zone that is deleted and a place that moves change no order.

  `off_minor:` is what a discount takes off the delivery (`MishkaCommerce.Offers.Applied`, `delivery_off_minor`). The buyer
  pays `delivery_minor`, and `price_minor` of the delivery stays what the way cost: whole numbers, as the snapshot has them.

  An offer that is not settled says so here too, by its `estimate` or `depends_on`, and the snapshot refuses it.
  """
  @spec to_snapshot(struct(), keyword()) :: %{delivery: map(), delivery_minor: non_neg_integer()}
  def to_snapshot(%{price: price, place: place} = offer, opts \\ []) do
    minor = WholeNumbers.minor(price)

    delivery =
      offer
      |> Map.take([
        :key,
        :name,
        :kind,
        :takes,
        :carrier,
        :zone_id,
        :zone_name,
        :ref,
        :valid_until,
        :needs_label,
        :pickup_point_id,
        :estimate,
        :custom
      ])
      |> Map.merge(%{
        kind: to_string(offer.kind),
        price_minor: minor,
        depends_on: offer.depends_on && to_string(offer.depends_on),
        pickup: place && Map.from_struct(place)
      })
      |> Map.reject(fn {_name, value} -> value in [nil, "", %{}] end)

    %{
      delivery: Map.replace_lazy(delivery, :valid_until, &Shapes.to_data/1),
      delivery_minor: max(0, minor - Keyword.get(opts, :off_minor, 0))
    }
  end
end
