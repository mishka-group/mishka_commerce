# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Delivered do
  @moduledoc """
  What of an order can be sent back: the pieces its buyer has, less those that were sent back already. The buyer has what is in a
  parcel that arrived. An order that is Delivered without a parcel, taken along in the shop for example, arrived whole.

  A declined return gives its pieces free again. What the pieces of one line are worth is a share of what the line cost with its tax,
  and all shares together are never more than that, whatever is left over by the rounding.
  """

  require Ash.Query

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery.Follow
  alias MishkaCommerce.Delivery.Helpers.Parcels
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Returns.Return

  @typedoc "One line of an order: how many of it the buyer has, how many of them are free to send back, and what was given for the others."
  @type piece :: %{
          line: struct(),
          got: non_neg_integer(),
          left: non_neg_integer(),
          back: Money.t()
        }

  @doc "The lines of the order the buyer has something of, in their order, and when they got the last of it."
  @spec of(struct()) :: %{pieces: [piece()], at: DateTime.t() | nil}
  def of(%{id: id, site_id: site_id} = order) do
    order = Ash.load!(order, :lines, tenant: site_id, authorize?: false)
    parcels = id |> Follow.parcels(site_id) |> Parcels.there()
    arrived = Enum.filter(parcels, &(&1.state == :delivered))
    {got, at} = got(order, parcels, arrived)
    before = before(order)

    pieces =
      for line <- Enum.sort_by(order.lines, & &1.position), units = got[line.id], units > 0 do
        {sent, back} = Map.get(before, line.id, {0, Amount.of(order.total.currency, 0)})
        %{line: line, got: units, left: max(units - sent, 0), back: back}
      end

    %{pieces: pieces, at: at}
  end

  defp got(%{stage: :delivered, lines: lines} = order, [], _arrived) do
    whole? = Path.handed?(order)
    units = for line <- lines, whole? or line.delivered, into: %{}, do: {line.id, line.quantity}
    {units, order.done_at || order.step_since}
  end

  defp got(_order, _parcels, arrived) do
    units =
      for %{lines: lines} <- arrived, line <- lines, reduce: %{} do
        sums -> Map.update(sums, line.order_line_id, line.quantity, &(&1 + line.quantity))
      end

    at = arrived |> Enum.map(& &1.delivered_at) |> Enum.reject(&is_nil/1)
    {units, Enum.max(at, DateTime, fn -> nil end)}
  end

  defp before(order) do
    for %{state: state, lines: lines} when state != :declined <- returns(order),
        line <- lines,
        reduce: %{} do
      sums ->
        Map.update(sums, line.order_line_id, {line.quantity, line.amount}, fn {units, amount} ->
          {units + line.quantity, Money.add!(amount, line.amount)}
        end)
    end
  end

  @doc "The returns of the order with their lines, the oldest first."
  @spec returns(struct()) :: [struct()]
  def returns(%{id: id, site_id: site_id}) do
    Return
    |> Ash.Query.filter(order_id == ^id)
    |> Ash.Query.sort(asked_at: :asc, id: :asc)
    |> Ash.Query.load(:lines)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  @doc "What `units` more of a piece are worth to its buyer, tax with it."
  @spec worth(piece(), pos_integer(), struct()) :: Money.t()
  def worth(%{line: line, got: got, left: left, back: back}, units, %{tax_included: included?}) do
    whole = if included?, do: line.total, else: Money.add!(line.total, line.tax)
    share = Decimal.div(got - left + units, line.quantity)
    whole |> Money.mult!(share) |> Amount.round() |> Amount.left(back)
  end

  @doc "What of the first delivery goes back with a thing that was broken or wrong: its price with its tax, once for an order."
  @spec postage(struct()) :: Money.t()
  def postage(%{total: %{currency: currency}} = order) do
    %{lines: lines} = Ash.load!(order, :lines, tenant: order.site_id, authorize?: false)

    tax =
      if order.tax_included,
        do: Amount.of(currency, 0),
        else: Amount.left(order.tax_total, lines |> Enum.map(& &1.tax) |> Amount.total(currency))

    given =
      for %{state: state} = one when state != :declined <- returns(order), do: one.delivery_back

    order.delivery_price |> Money.add!(tax) |> Amount.left(Amount.total(given, currency))
  end
end
