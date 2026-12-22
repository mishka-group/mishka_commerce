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

  The sums (`items`, `subtotal_minor`, `weight_grams`) come from the lines, unless a caller with no lines says them.
  `subtotal_minor` is what the items cost after the discounts. A line that is not `delivered`, such as a file, weighs
  nothing here and still counts for the amount of the cart.

  With no `country` the answer is an estimate for a buyer at home. `distance` is how far the buyer is from the shop, in
  the store's own unit, for a caller that knows it.

  Commerce writes the `currency` and adds the weight of the usual box before anybody else sees it.
  """

  use GuardedStruct

  alias MishkaCommerce.Carts.Snapshot

  guardedstruct authorized_fields: true do
    field :site_id, String.t(), enforce: true, derives: "validate(string, not_empty)"
    field :currency, String.t(), derives: "validate(optional=[string])"

    field :country, String.t(),
      derives: "sanitize(trim, upcase) validate(optional=[string, regex=^[A-Z]{2}$])"

    field :region, String.t(), derives: "validate(optional=[string, max_len=120])"
    field :postcode, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=20])"

    field :distance, number(),
      doc: "In kilometres, or in miles for a store that weighs in pounds."

    field :items, integer(), default: 0, derives: "validate(integer, min_len=0)"
    field :subtotal_minor, integer(), default: 0, derives: "validate(integer, min_len=0)"
    field :weight_grams, integer(), default: 0, derives: "validate(integer, min_len=0)"

    sub_field :lines, list(struct()), structs: true, authorized_fields: true, default: [] do
      field :variant_id, String.t(), derives: "validate(optional=[uuid])"
      field :kind, String.t(), derives: "validate(optional=[string, max_len=60])"
      field :quantity, integer(), enforce: true, derives: "validate(integer, min_len=1)"
      field :unit_minor, integer(), enforce: true, derives: "validate(integer, min_len=0)"
      field :discount_minor, integer(), default: 0, derives: "validate(integer, min_len=0)"
      field :weight_grams, integer(), default: 0, derives: "validate(integer, min_len=0)"
      field :delivered, boolean(), default: true, derives: "validate(boolean)"
    end
  end

  @doc "The request for facts of a caller, with its sums."
  @spec new(map()) :: {:ok, t()} | {:error, term()}
  def new(facts) do
    with {:ok, request} <- builder(facts), do: {:ok, summed(request)}
  end

  defp summed(%__MODULE__{lines: []} = request), do: request

  defp summed(%__MODULE__{lines: lines} = request) do
    parcel = Enum.filter(lines, & &1.delivered)

    %{
      request
      | items: Enum.sum_by(parcel, & &1.quantity),
        weight_grams: Enum.sum_by(parcel, &(&1.weight_grams * &1.quantity)),
        subtotal_minor: Enum.sum_by(lines, &(&1.unit_minor * &1.quantity - &1.discount_minor))
    }
  end

  @doc """
  The facts of a cart's snapshot. `delivered?` says of a line whether it goes in the parcel
  (`MishkaCommerce.Catalogue.Kinds.needs_delivery?/1` knows).
  """
  @spec of_snapshot(Snapshot.t(), String.t(), (struct() -> boolean())) :: map()
  def of_snapshot(%Snapshot{lines: lines} = snapshot, site_id, delivered? \\ fn _line -> true end) do
    place = Map.take(snapshot.ship_to || %{}, [:country, :region, :postcode])

    Map.merge(place, %{
      site_id: site_id,
      lines: Enum.map(lines, &line(&1, delivered?))
    })
  end

  defp line(line, delivered?) do
    line
    |> Map.take([:variant_id, :kind, :quantity, :unit_minor, :discount_minor])
    |> Map.merge(%{weight_grams: line.weight_grams || 0, delivered: delivered?.(line)})
  end
end
