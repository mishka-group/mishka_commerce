# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Resend do
  @moduledoc """
  The same pieces sent once more, for a parcel that was lost or broken: an order of the same buyer, address and way that costs nothing, made as a person of the store makes one
  (`MishkaCommerce.place_order_by_hand/3`), so it takes stock, stands in the list to pack and has a history like any other.

      {:ok, order} = Resend.make(parcel, tenant: site_id, actor: seller)

  The parcel keeps which order it is (`resent_order_id`), and the history of both orders names the other. Pressed twice it is one order. Once that one was cancelled, it may be
  made again.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Delivery.{Follow, ShipmentLine}
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Orders.Changes.Happened
  alias MishkaCommerce.Orders.{Order, OrderLine}

  @line [
          :reference,
          :product_id,
          :variant_id,
          :name,
          :variant_name,
          :sku,
          :kind,
          :weight_grams,
          :image
        ] ++
          [:look, :option_values, :product_data, :variant_data]
  @gone ~w(ref valid_until price custom)
  @sendable [:on_its_way, :out, :delivered, :lost, :back]

  @doc "Whether the pieces of the parcel can be sent again by now: it left, and no other order does it already."
  @spec may(struct()) :: :ok | {:error, String.t()}
  def may(%{test: true}), do: {:error, gettext("A test order is not sent.")}

  def may(%{state: state}) when state not in @sendable,
    do: {:error, gettext("This parcel did not leave yet.")}

  def may(%{resent_order_id: nil}), do: :ok

  def may(%{resent_order_id: id, site_id: site_id}) do
    case Ash.get(Order, id, tenant: site_id, authorize?: false, not_found_error?: false) do
      {:ok, %{state: state, number: number}} when state != :ended ->
        {:error, gettext("Its items are sent again already, with {$number}.", number: number)}

      _cancelled_or_gone ->
        :ok
    end
  end

  @doc "Makes the order, as the person of `opts` (`:tenant`, `:actor`)."
  @spec make(struct(), keyword()) :: {:ok, struct()} | {:error, String.t() | term()}
  def make(%{site_id: site_id} = parcel, opts) do
    first = Follow.order(parcel.order_id, site_id)

    with :ok <- may(parcel),
         {:ok, snapshot} <- snapshot(first, packed(parcel.id, site_id)),
         {:ok, order} <-
           placed(press("resend:#{parcel.id}:#{parcel.resent_order_id}"), snapshot, opts) do
      kept(parcel, first, order, opts[:actor])
      {:ok, order}
    end
  end

  @doc """
  Sends `pieces` of an order once more, how many by the id of their line, by an order that costs nothing. `press:` names the press, so
  the same one twice is one order, and `by:` is the person who may do it, as whoever asks has seen.
  """
  @spec again(struct(), %{String.t() => pos_integer()}, keyword()) ::
          {:ok, struct()} | {:error, String.t() | term()}
  def again(%{site_id: site_id} = order, pieces, opts) do
    with {:ok, snapshot} <- snapshot(order, units(pieces, site_id)) do
      opts[:press]
      |> press()
      |> placed(snapshot, tenant: site_id, actor: opts[:by], authorize?: false)
    end
  end

  defp placed(press, snapshot, opts) do
    case MishkaCommerce.place_order_by_hand(press, snapshot, %{way: nil}, opts) do
      {:ok, order} -> {:ok, order}
      {:refuse, sentence} -> {:error, sentence}
      {:error, error} -> {:error, error}
      _short -> {:error, gettext("There is not enough on the shelf to send it again.")}
    end
  end

  defp press(name) do
    <<name::binary-size(16), _rest::binary>> = :crypto.hash(:sha256, name)
    Ecto.UUID.load!(name)
  end

  defp snapshot(order, lines) do
    nothing = Amount.of(order.total.currency, 0)

    %{
      currency: to_string(order.total.currency),
      language: order.language,
      email: order.email && to_string(order.email),
      customer_id: order.customer_id,
      customer_name: order.customer_name,
      ship_to: order.ship_to,
      delivery: way(order.delivery),
      items: nothing,
      total: nothing,
      lines: for({line, units} <- lines, do: line(line, units, nothing))
    }
    |> Map.reject(fn {_name, value} -> value in [nil, ""] end)
    |> Shapes.to_data()
    |> Snapshot.builder()
    |> case do
      {:ok, snapshot} ->
        {:ok, snapshot}

      {:error, _wrong} ->
        {:error, gettext("Its address is not whole any more, so nothing can be sent again.")}
    end
  end

  defp way(nil), do: nil
  defp way(delivery), do: delivery |> Shapes.to_data() |> Map.drop(@gone)

  defp line(line, units, nothing) do
    line
    |> Map.take(@line)
    |> Map.reject(fn {_name, value} -> value in [nil, ""] end)
    |> Map.merge(%{quantity: units, unit: nothing, total: nothing, delivered: true})
  end

  defp packed(shipment_id, site_id) do
    ShipmentLine
    |> Ash.Query.filter(shipment_id == ^shipment_id)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Map.new(&{&1.order_line_id, &1.quantity})
    |> units(site_id)
  end

  defp units(units, site_id) do
    ids = Map.keys(units)

    OrderLine
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.sort(position: :asc)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(&{&1, units[&1.id]})
  end

  defp kept(%{resent_order_id: id}, _first, %{id: id}, _actor), do: :ok

  defp kept(%{site_id: site_id} = parcel, first, order, actor) do
    Ash.update!(parcel, %{resent_order_id: order.id},
      action: :system_resent,
      tenant: site_id,
      authorize?: false
    )

    by = Happened.done_by(actor)
    part = parcel.part

    for {row, what, other} <- [{first, "sent_again", order}, {order, "in_place_of", first}] do
      facts = %{"what" => what, "parcel" => part, "other" => other.number}
      {:ok, _event} = Happened.write(row, :parcel, Map.put(by, :facts, facts))
    end

    :ok
  end
end
