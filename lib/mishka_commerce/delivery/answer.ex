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
  buyer whose postcode or distance is not known yet, and is asked again once it is. `left_out` says what is not
  offered to this cart, and `why`, for the seller's eyes.
  """

  use GuardedStruct

  @whys [:none, :failed, :slow, :wrong_answer, :off, :refused, :below_smallest, :outside]

  guardedstruct authorized_fields: true do
    field :site_id, String.t(), enforce: true, derives: "validate(string)"
    field :currency, String.t(), enforce: true, derives: "validate(string)"
    field :country, String.t(), derives: "validate(optional=[string])"
    field :estimate, boolean(), default: false, doc: "Whether nobody said where it goes."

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

      field :price_minor, integer(),
        enforce: true,
        derives: "validate(not_nil_value, integer, min_len=0, max_len=100000000000)"

      field :pickup_point_id, String.t(), derives: "validate(optional=[uuid])"

      field :depends_on, atom(), derives: "validate(enum=Atom[postcode::distance])"
    end

    sub_field :left_out, list(struct()), structs: true, default: [] do
      field :name, String.t(), enforce: true
      field :why, atom(), enforce: true
      field :minor, integer(), doc: "The smallest order, when the cart is below it."
    end
  end

  @typedoc "Why something is not offered to a cart."
  @type why ::
          :none | :failed | :slow | :wrong_answer | :off | :refused | :below_smallest | :outside

  @doc "Every reason something can be left out for."
  @spec whys() :: [why()]
  def whys, do: @whys

  @doc "The offer `key` of the answer."
  @spec fetch(t(), String.t()) :: {:ok, struct()} | :error
  def fetch(%__MODULE__{offers: offers}, key) do
    case Enum.find(offers, &(&1.key == key)) do
      nil -> :error
      offer -> {:ok, offer}
    end
  end

  @doc "A picked offer as a cart's snapshot keeps it (`MishkaCommerce.Carts.Snapshot`)."
  @spec to_snapshot(struct()) :: %{delivery: map(), delivery_minor: non_neg_integer()}
  def to_snapshot(%{key: key, name: name, price_minor: minor} = offer) do
    delivery = %{key: key, name: name, pickup_point_id: offer.pickup_point_id}

    %{
      delivery: Map.reject(delivery, fn {_name, value} -> is_nil(value) end),
      delivery_minor: minor
    }
  end
end
