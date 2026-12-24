# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.ParcelFields do
  @moduledoc """
  What the forms of parcels offer: the pieces of an order nobody packed yet, the boxes of its store and its couriers. The page reads them as it opens the window and hands them
  over in the `defaults` of the form (`pack/2`, `number/1`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery.Changes.Packed
  alias MishkaCommerce.Delivery.Follow
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Plugin.Carrier
  alias MishkaCommerce.Plugins
  alias MishkaCommerceWeb.FieldTypes.Measure
  alias MishkaCommerceWeb.Parts.Orders.OrderMoves

  @doc "The defaults of the form that packs `order` (`MishkaCommerce.Delivery.ToSend`)."
  @spec pack(struct()) :: map()
  def pack(%{id: id, site_id: site_id, to_pack: %{pieces: pieces}} = order) do
    left = Enum.filter(pieces, &(&1.left > 0))
    usual = Packed.usual(site_id)

    %{
      about: id,
      store: site_id,
      pieces: for(piece <- left, do: {called(piece), piece.id}),
      units: Map.new(left, &{&1.id, &1.left}),
      boxes: for(box <- Follow.boxes(site_id), do: {Bidi.dotted([box.name, box.size]), box.id}),
      box: usual && usual.id,
      unit: order.weight_unit
    }
  end

  defp called(%{name: name, variant_name: options, sku: sku}),
    do: Bidi.dotted([name, options, sku])

  @doc "The defaults of the form that writes the number of `parcel`."
  @spec number(struct()) :: map()
  def number(%{id: id, site_id: site_id} = parcel) do
    parcel
    |> Map.take([:tracking_number, :carrier, :carrier_name, :tracking_url])
    |> Map.merge(%{
      about: id,
      store: site_id,
      couriers:
        for plugin <- Plugins.all(Carrier, site_id) do
          %{key: key, label: label} = plugin.info()
          {label, key}
        end
    })
  end

  @doc "The defaults of the form that hands `parcel` over at the shop."
  @spec fetch(struct(), map()) :: map()
  def fetch(%{id: id, order_id: order_id, site_id: site_id}, user) do
    order = Follow.order(order_id, site_id)
    owed? = order.payment_state == :on_delivery
    takes? = owed? and OrderMoves.may?(user, :payment)
    owed = if takes?, do: order |> Path.missing() |> Amount.words()
    %{about: id, store: site_id, owed?: owed?, owed: owed}
  end

  @doc "Whether the money of the order is still to take at the counter."
  @spec owed?(map()) :: boolean()
  def owed?(state), do: given(state, :owed?, false)

  @doc "What is said of the money at the counter. That it is there is for who works on payments, who alone sees how much it is."
  @spec moneys(map()) :: [map()]
  def moneys(state) do
    owed = given(state, :owed, nil)

    have = %{
      label: gettext("I have the money"),
      value: :have,
      description: owed && gettext("{$amount}. The order is paid then", amount: owed)
    }

    later = %{
      label: gettext("Not yet"),
      value: :later,
      description: gettext("The order stays to be paid")
    }

    if owed, do: [have, later], else: [later]
  end

  @doc false
  def pieces(state), do: given(state, :pieces, [])
  @doc false
  def boxes_of(state), do: given(state, :boxes, [])
  @doc false
  def couriers(state), do: given(state, :couriers, [])
  @doc false
  def couriers?(state), do: couriers(state) != []

  @doc false
  def weight(state),
    do: state |> given(:unit, :metric) |> Measure.grams(min: 1, max: 1_000_000)

  defp given(%{defaults: %{} = defaults}, name, otherwise), do: Map.get(defaults, name, otherwise)
  defp given(_state, _name, otherwise), do: otherwise
end
