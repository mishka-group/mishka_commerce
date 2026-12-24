# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Maps.Orders do
  @moduledoc """
  The orders, one a row, for the books and the courier. They are only taken out: an order is made by a checkout or by hand, with its
  payment and its stock, and a file has neither.
  """

  @behaviour MishkaCommerce.Io.Mapping

  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCommerce.Io.Cells, only: [joined: 1, money: 1, plain: 1]
  import MishkaCommerce.Io.Mapping, only: [column: 2]

  alias MishkaCommerce.Io.OwnFields
  alias MishkaCommerce.Orders.Order

  @load [:step_label, :currency, :lines]
  @address [:name, :line1, :line2, :city, :region, :postcode, :country, :phone]

  @impl true
  def key, do: "orders"

  @impl true
  def label, do: gettext("Orders")

  @impl true
  def permissions, do: ["admin:dashboard:commerce:order", "admin:api:commerce:order"]

  @impl true
  def find_by, do: []

  @impl true
  def columns(site_id) do
    [
      column("id", gettext("Id")),
      column("number", gettext("Number")),
      column("placed_at", gettext("Placed at")),
      column("step", gettext("Step")),
      column("payment", gettext("Payment")),
      column("customer", gettext("Customer")),
      column("email", gettext("Email")),
      column("things", gettext("Things")),
      column("currency", gettext("Currency")),
      column("total", gettext("Total")),
      column("paid", gettext("Paid")),
      column("refunded", gettext("Refunded")),
      column("discount_code", gettext("Discount code")),
      column("payment_way", gettext("Paid with")),
      column("ship_name", gettext("Name at the address")),
      column("ship_line1", gettext("Street and number")),
      column("ship_line2", gettext("Second line")),
      column("ship_city", gettext("City")),
      column("ship_region", gettext("State or province")),
      column("ship_postcode", gettext("Postcode")),
      column("ship_country", gettext("Country")),
      column("ship_phone", gettext("Phone")),
      column("language", gettext("Language")),
      column("test", gettext("Test order"))
    ] ++ OwnFields.columns(:order, site_id)
  end

  @impl true
  def query(%{opts: opts}),
    do: Order |> Ash.Query.for_read(:read, %{}, opts) |> Ash.Query.load(@load)

  @impl true
  def rows(orders, scope) do
    own = OwnFields.cells(orders, :order, scope)
    Enum.zip_with(orders, own, &[Map.merge(of_order(&1), &2)])
  end

  defp of_order(order) do
    Map.merge(address(order.ship_to), %{
      "id" => order.id,
      "number" => order.number,
      "placed_at" => plain(order.placed_at),
      "step" => plain(order.step_label),
      "payment" => plain(order.payment_state),
      "customer" => plain(order.customer_name),
      "email" => plain(order.email),
      "things" => things(order.lines),
      "currency" => plain(order.currency),
      "total" => money(order.total),
      "paid" => money(order.paid),
      "refunded" => money(order.refunded),
      "discount_code" => plain(order.discount_code),
      "payment_way" => plain(order.payment_way),
      "language" => plain(order.language),
      "test" => plain(order.test)
    })
  end

  defp things(lines) when is_list(lines),
    do: joined(for line <- lines, do: "#{line.sku || line.name} x #{line.quantity}")

  defp things(_hidden), do: nil

  defp address(%{} = address) when not is_struct(address, Ash.ForbiddenField) do
    for name <- @address, into: %{} do
      value = Map.get(address, name) || Map.get(address, to_string(name))
      {"ship_#{name}", plain(value)}
    end
  end

  defp address(_none), do: %{}
end
