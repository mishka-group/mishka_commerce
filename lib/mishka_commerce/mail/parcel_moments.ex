# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.ParcelMoments do
  @moduledoc """
  The emails of a parcel (`MishkaCommerce.Delivery.Shipment`), as `MishkaCommerce.Mail.Moments` has those of an order. It runs in the job of its signal and looks at the parcel as
  it is by then.

  | Email | Goes when | Once for each |
  |---|---|---|
  | `shipped` | it left, unless the buyer fetches it | parcel |
  | `pickready` | it is packed and the buyer fetches it, with its code | parcel |
  | `delivered` | the buyer has every parcel of the order | order |

  Each waits a minute (`MishkaCommerce.Mail.Moments.wait/1`), and is asked again as it leaves (`still?/2`), so a parcel that is taken back in that time tells nobody.
  """

  use Ash.Resource.Actions.Implementation

  alias MishkaCommerce.Delivery.{Follow, Shipment}
  alias MishkaCommerce.Delivery.Helpers.Parcels
  alias MishkaCommerce.Mail

  @left [:on_its_way, :out, :delivered]

  @impl true
  def run(%{arguments: %{signal: %{shipment_id: id}}, tenant: site_id}, _opts, _context) do
    with %{} = parcel <- parcel(id, site_id),
         {email, facts} <- letter(parcel, Follow.order(parcel.order_id, site_id)),
         {:error, error} <- Mail.post(site_id, email, facts) do
      {:error, error}
    else
      _nobody_to_tell_or_told -> :ok
    end
  end

  @doc "The parcel a letter is about, with what is in it, nil when it is gone."
  @spec parcel(String.t() | nil, String.t()) :: struct() | nil
  def parcel(nil, _site_id), do: nil

  def parcel(id, site_id) do
    Ash.get!(Shipment, id,
      tenant: site_id,
      authorize?: false,
      not_found_error?: false,
      load: [:lines, :parts, :place]
    )
  end

  defp letter(parcel, order) do
    email =
      Enum.find(["delivered", "shipped", "pickready"], fn email -> due?(email, parcel, order) end)

    once = if email == "delivered", do: order.id, else: parcel.id
    if email, do: {email, %{once: once, order_id: order.id, shipment_id: parcel.id}}
  end

  @doc "Whether a letter about the parcel is still right."
  @spec still?(String.t(), struct()) :: boolean()
  def still?("shipped", %{state: state}), do: state in @left
  def still?("pickready", %{state: state}), do: state == :packed

  def still?("delivered", %{order_id: order_id, site_id: site_id} = parcel),
    do: due?("delivered", parcel, Follow.order(order_id, site_id))

  def still?(_another, _parcel), do: true

  defp due?(_email, _parcel, %{state: :ended}), do: false
  defp due?("shipped", %{way: way, state: state}, _order), do: way == :sent and state in @left

  defp due?("pickready", %{way: way, state: state}, _order),
    do: way == :pickup and state == :packed

  defp due?("delivered", %{way: :sent, state: :delivered}, %{lines: lines} = order),
    do: Parcels.step(lines, Follow.parcels(order.id, order.site_id)) == "delivered"

  defp due?("delivered", _parcel, _order), do: false
end
