# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Request do
  @moduledoc """
  What is to be delivered, and where: what `MishkaCommerce.Delivery.offers/2` is asked, and what a plugin's rate or a
  courier is given.

      Request.builder(%{
        site_id: site_id,
        country: "US",
        postcode: "97201",
        lines: [%{quantity: 2, unit_minor: 2400, weight_grams: 350}]
      })

  `builder/1` is the one way to make it, and works the sums out of the lines: `items`, `subtotal_minor`, `weight_grams` and
  `unweighed`. A caller with no lines says the first three itself. `subtotal_minor` is what the items cost after the discounts. A line
  that is not `delivered`, such as a file, weighs nothing here and still counts for the amount of the cart.

  ## A weight nobody wrote

  A line whose `weight_grams` is nil is a product the seller gave no weight. `unweighed` counts its items, and the
  `weight_grams` of the request is **nil**, never the weight of the others: a price made of half a weight is a wrong price.

  ## The address

  With no `country` the answer is an `estimate` for a buyer at home. The street, the city, the region and the postcode are for a
  courier that asks for them, and none of it is written down. `distance` is how far the buyer is from the shop, in the
  store's own unit. It is asked of a plugin (`MishkaCommerce.Plugin.Distance`), or given by code of the server that knows it. It never
  comes from a browser.

  ## What Commerce writes

  The `currency`, `estimate`, the usual `box` with its weight on top of the items, and `ship_from`, the store's own address
  unless the caller names another, such as a second warehouse. `parcels` is for a caller that splits the order, and `way` is
  `:back` for a parcel that is returned.

  **A request may gain fields.** A plugin matches on those it reads, never on the whole.
  """

  use GuardedStruct

  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Countries

  guardedstruct authorized_fields: true do
    field :site_id, String.t(), enforce: true, derives: "validate(string, not_empty)"
    field :currency, String.t(), derives: "validate(optional=[string])"
    field :way, atom(), default: :out, derives: "validate(enum=Atom[out::back])"

    field :estimate, boolean(),
      default: false,
      derives: "validate(boolean)",
      doc: "Whether nobody said where it goes. Then `country` is the store's own."

    field :country, String.t(), validator: {Countries, :valid}
    field :region, String.t(), derives: "validate(optional=[string, max_len=120])"
    field :city, String.t(), derives: "validate(optional=[string, max_len=120])"
    field :line1, String.t(), derives: "validate(optional=[string, max_len=200])"
    field :line2, String.t(), derives: "validate(optional=[string, max_len=200])"
    field :postcode, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=20])"

    field :distance, number(),
      doc: "In kilometres, or in miles for a store that weighs in pounds."

    field :items, integer(), default: 0, derives: "validate(integer, min_len=0)"
    field :subtotal_minor, integer(), default: 0, derives: "validate(integer, min_len=0)"

    field :weight_grams, integer(),
      derives: "validate(optional=[integer, min_len=0])",
      doc: "Of all of it with the box, or nil while a product has no weight."

    field :unweighed, integer(),
      default: 0,
      derives: "validate(integer, min_len=0)",
      doc: "How many of the items have no weight."

    sub_field :lines, list(struct()), structs: true, authorized_fields: true, default: [] do
      field :variant_id, String.t(), derives: "validate(optional=[uuid])"
      field :kind, String.t(), derives: "validate(optional=[string, max_len=60])"
      field :quantity, integer(), enforce: true, derives: "validate(integer, min_len=1)"
      field :unit_minor, integer(), enforce: true, derives: "validate(integer, min_len=0)"
      field :discount_minor, integer(), default: 0, derives: "validate(integer, min_len=0)"
      field :weight_grams, integer(), derives: "validate(optional=[integer, min_len=0])"
      field :delivered, boolean(), default: true, derives: "validate(boolean)"
    end

    sub_field :box, struct(), authorized_fields: true do
      field :name, String.t(), derives: "validate(optional=[string, max_len=80])"
      field :length_mm, integer(), derives: "validate(optional=[integer, min_len=1])"
      field :width_mm, integer(), derives: "validate(optional=[integer, min_len=1])"
      field :height_mm, integer(), derives: "validate(optional=[integer, min_len=1])"
      field :weight_grams, integer(), derives: "validate(optional=[integer, min_len=0])"
    end

    sub_field :parcels, list(struct()), structs: true, authorized_fields: true, default: [] do
      field :reference, String.t(), derives: "validate(optional=[string, max_len=100])"
      field :length_mm, integer(), derives: "validate(optional=[integer, min_len=1])"
      field :width_mm, integer(), derives: "validate(optional=[integer, min_len=1])"
      field :height_mm, integer(), derives: "validate(optional=[integer, min_len=1])"
      field :weight_grams, integer(), derives: "validate(optional=[integer, min_len=0])"
    end

    sub_field :ship_from, struct(), authorized_fields: true do
      field :name, String.t(), derives: "validate(optional=[string, max_len=200])"
      field :address, String.t(), derives: "validate(optional=[string, max_len=400])"
      field :city, String.t(), derives: "validate(optional=[string, max_len=120])"
      field :region, String.t(), derives: "validate(optional=[string, max_len=120])"
      field :postcode, String.t(), derives: "validate(optional=[string, max_len=20])"
      field :phone, String.t(), derives: "validate(optional=[string, max_len=40])"
      field :country, String.t(), validator: {Countries, :valid}
    end
  end

  @amounts [:quantity, :unit_minor, :discount_minor, :weight_grams]

  @doc false
  def main_validator(%{lines: [_ | _] = lines} = given) do
    cond do
      not Enum.all?(lines, &whole?/1) ->
        {:ok, given}

      Enum.any?(lines, &(amount(&1, :discount_minor) > full(&1))) ->
        message = "a discount is at most what its line costs"
        {:error, [%{field: :lines, action: :main_validator, message: message}]}

      true ->
        {:ok, Map.merge(given, sums(lines))}
    end
  end

  def main_validator(given) do
    items = amount(given, :items)
    unweighed = if is_nil(Map.get(given, :weight_grams)), do: items, else: 0
    {:ok, Map.put(given, :unweighed, unweighed)}
  end

  defp whole?(line) do
    Enum.all?(@amounts, fn name ->
      value = Map.get(line, name)
      is_nil(value) or is_integer(value)
    end)
  end

  defp sums(lines) do
    parcel = Enum.reject(lines, &(Map.get(&1, :delivered) == false))
    {weighed, unweighed} = Enum.split_with(parcel, &is_integer(Map.get(&1, :weight_grams)))

    %{
      items: Enum.sum_by(parcel, &amount(&1, :quantity)),
      subtotal_minor: Enum.sum_by(lines, &(full(&1) - amount(&1, :discount_minor))),
      unweighed: Enum.sum_by(unweighed, &amount(&1, :quantity)),
      weight_grams: if(unweighed == [], do: Enum.sum_by(weighed, &weight/1))
    }
  end

  defp full(line), do: amount(line, :unit_minor) * amount(line, :quantity)
  defp weight(line), do: amount(line, :weight_grams) * amount(line, :quantity)
  defp amount(amounts, name), do: Map.get(amounts, name) || 0

  @doc """
  The facts of a cart's snapshot, for `builder/1`. `delivered?` says of a line whether it goes in the parcel
  (`MishkaCommerce.Catalogue.Kinds.needs_delivery?/1` knows). A line with no weight stays without one.
  """
  @spec of_snapshot(Snapshot.t(), String.t(), (struct() -> boolean())) :: map()
  def of_snapshot(%Snapshot{lines: lines} = snapshot, site_id, delivered? \\ fn _line -> true end) do
    (snapshot.ship_to || %{})
    |> Map.take([:country, :region, :city, :line1, :line2, :postcode])
    |> Map.merge(%{site_id: site_id, lines: Enum.map(lines, &line(&1, delivered?))})
  end

  defp line(line, delivered?) do
    line
    |> Map.take([:variant_id, :kind, :quantity, :unit_minor, :discount_minor, :weight_grams])
    |> Map.put(:delivered, delivered?.(line))
  end
end
