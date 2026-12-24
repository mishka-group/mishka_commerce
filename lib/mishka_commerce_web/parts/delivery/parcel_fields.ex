# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.ParcelFields do
  @moduledoc """
  What the forms of parcels offer: the pieces of an order nobody packed yet, the boxes of its store and its couriers. The page reads them as it opens the window and hands them
  over in the `defaults` of the form (`pack/2`, `number/1`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Delivery.Box
  alias MishkaCommerce.Delivery.Changes.Packed
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerce.Plugin.Carrier
  alias MishkaCommerce.Plugins
  alias MishkaCommerceWeb.FieldTypes.Measure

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
      boxes: for(box <- boxes(site_id), do: {Bidi.dotted([box.name, box.size]), box.id}),
      box: usual && usual.id,
      unit: order.weight_unit
    }
  end

  defp called(%{name: name, variant_name: options, sku: sku}),
    do: Bidi.dotted([name, options, sku])

  defp boxes(site_id) do
    Box
    |> Ash.Query.filter(is_nil(removed_at))
    |> Ash.Query.sort(usual: :desc, name: :asc)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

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
  @spec fetch(struct()) :: map()
  def fetch(%{id: id, site_id: site_id}), do: %{about: id, store: site_id}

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
