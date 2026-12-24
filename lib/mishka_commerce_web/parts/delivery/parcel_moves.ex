# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.ParcelMoves do
  @moduledoc """
  What the pages Fulfilment and One parcel do to parcels, one or up to a hundred at once, with the words of the toast and what its Undo takes back.

  Every parcel is written in its own store as the person who pressed, so a master on All stores moves each where it lives, and one that is refused
  stops no other.

  An Undo is `{:parcel_undo, action, ids}`. There is none once the buyers are written to at once, which is what the emails of the store say (`mails?/2`): a letter does
  not come back.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Delivery.{Shipment, ToSend}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Mail.{Kind, Templates}
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Permissions
  alias MishkaCommerceWeb.Parts.Orders.OrderMoves
  alias MishkaCommerceWeb.Shared.Refusal
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.Socket

  @most 100
  @row [:to_pack, :picked_up, :weight_unit, parcels: [:pieces, :moves]]
  @parcel [
    :lines,
    :pieces,
    :parts,
    :place,
    :number,
    :order_state,
    :order_money,
    :goes_to,
    :slip_lines
  ]
  @undone %{open: :pack, take_back: :hand_over, not_arrived: :arrive}

  @doc "Whether `user` may do this kind of thing to an order (`MishkaCommerce.Permissions`)."
  @spec may?(map() | nil, atom()) :: boolean()
  def may?(user, what),
    do: AccessPermissions.match?(user, %{}, permissions: Permissions.names(what))

  @doc "How many parcels one press may move."
  @spec most() :: pos_integer()
  def most, do: @most

  ## What there is

  @doc "The orders `ids` as whoever packs reads them, with their pieces and parcels, in the order of `ids`."
  @spec orders([String.t()], map()) :: [struct()]
  def orders(ids, user) do
    ToSend
    |> Ash.Query.filter(id in ^ids)
    |> over(user)
    |> Ash.Query.load(@row)
    |> Ash.read!()
    |> Enum.sort_by(fn %{id: id} -> Enum.find_index(ids, &(&1 == id)) end)
  end

  @doc "The orders of a lane, the oldest first, at most as many as one press may move."
  @spec in_lane(String.t(), map()) :: [struct()]
  def in_lane(lane, %{site_id: site_id} = user) do
    ToSend
    |> Ash.Query.filter(^ToSend.in_lane(lane, site_id))
    |> Ash.Query.sort(pack_first: :desc, paid_at: :asc_nils_last, id: :asc)
    |> Ash.Query.limit(@most)
    |> over(user)
    |> Ash.Query.load(@row)
    |> Ash.read!()
  end

  defp over(query, %{site_id: site_id} = user) do
    Ash.Query.for_read(
      Reader.over(query, site_id),
      Reader.action(site_id, :read, :master_read),
      %{},
      Reader.opts(user)
    )
  end

  @doc "The parcels that wait for a courier in the lane of those that wait, the first packed first."
  @spec waiting(map()) :: [struct()]
  def waiting(user) do
    for %{state: :open, parcels: parcels} <- in_lane("waits", user),
        %{state: :packed, way: :sent} = parcel <- parcels,
        do: parcel
  end

  @doc "Whether the store writes the email `key` to a buyer."
  @spec mails?(String.t(), String.t()) :: boolean()
  def mails?(key, site_id) do
    case Kind.fetch(key, site_id) do
      {:ok, kind} -> Templates.on?(kind, Templates.of(key, site_id))
      :error -> false
    end
  end

  ## Many at once

  @doc "Does `action` to each of `parcels`, and answers those it was done to and why the first other one was not."
  @spec each(atom(), [struct()], map()) :: {[struct()], String.t() | nil}
  def each(action, parcels, user) do
    parcels
    |> Enum.take(@most)
    |> Enum.reduce({[], nil}, fn parcel, {done, why} ->
      case act(action, parcel, %{}, user) do
        {:ok, now} -> {[now | done], why}
        {:error, sentence} -> {done, why || sentence}
      end
    end)
    |> then(fn {done, why} -> {Enum.reverse(done), why} end)
  end

  @doc "Does `action` to one parcel as `user`, in its own store."
  @spec act(atom(), struct(), map(), map()) :: {:ok, struct()} | {:error, String.t()}
  def act(action, %{site_id: site_id} = parcel, facts, user) do
    scope = Reader.acting(user, site_id)

    parcel
    |> Ash.Changeset.for_update(action, facts, scope)
    |> Ash.update()
    |> answered()
  end

  @doc "Packs all that is left of `order` in the usual box, or what `facts` say."
  @spec pack(struct(), map(), map()) :: {:ok, struct()} | {:error, String.t()}
  def pack(%{id: id, site_id: site_id}, facts, user) do
    Shipment
    |> Ash.Changeset.for_create(
      :pack,
      Map.put(facts, :order_id, id),
      Reader.acting(user, site_id)
    )
    |> Ash.create()
    |> answered()
  end

  defp answered({:ok, done}), do: {:ok, done}
  defp answered({:error, error}), do: {:error, OrderMoves.refused(error)}

  @doc "Packs the orders, and has a job buy the label of each whose courier sells one."
  @spec pack_all([struct()], map()) :: {[struct()], String.t() | nil}
  def pack_all(orders, user) do
    orders
    |> Enum.take(@most)
    |> Enum.map(&packed(&1, sells?(&1), user))
    |> Enum.split_with(&match?({:ok, _parcel}, &1))
    |> then(fn {done, refused} ->
      {Enum.map(done, &elem(&1, 1)), Enum.find_value(refused, &elem(&1, 1))}
    end)
  end

  defp packed(order, sells?, user) do
    with {:ok, parcel} = done <- pack(order, %{}, user) do
      _asked = if sells?, do: act(:want_label, parcel, %{}, user)
      done
    end
  end

  @doc "Whether the courier the buyer picked sells the store a label."
  @spec sells?(struct()) :: boolean()
  def sells?(%{to_pack: %{picked: {key, _service}}, site_id: site_id}) do
    case MishkaCommerce.Delivery.Couriers.fetch(key, site_id) do
      {:ok, plugin} -> plugin in MishkaCommerce.Delivery.Couriers.selling(site_id)
      :error -> false
    end
  end

  def sells?(_no_courier), do: false

  @doc "Takes `action` back for the parcels `ids`, those that did not go on since."
  @spec undo(Socket.t(), atom(), [String.t()]) :: Socket.t()
  def undo(%{assigns: %{current_user: user}} = socket, action, ids)
      when is_map_key(@undone, action) do
    parcels = parcels(ids, user)
    {done, why} = each(action, parcels, user)

    if length(done) == length(ids),
      do: Toast.push(socket, :info, back(action, length(done))),
      else:
        Toast.push(
          socket,
          :warn,
          why || gettext("Somebody did more with it since, so it stays as it is.")
        )
  end

  @doc "The parcels `ids` that `user` may read, with all that is printed of them."
  @spec parcels([String.t()], map()) :: [struct()]
  def parcels(ids, %{site_id: site_id} = user) do
    Shipment
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
    |> Ash.Query.load(@parcel)
    |> Ash.read!()
  end

  defp back(:open, _count), do: gettext("Taken back. It is to pack again.")
  defp back(:take_back, _count), do: gettext("Taken back. It waits for the courier again.")
  defp back(:not_arrived, _count), do: gettext("Taken back. It is on its way again.")

  @doc "Moves an order on to the next own step of its store, such as Picked."
  @spec on(struct(), String.t(), map()) :: OrderMoves.outcome()
  def on(%{id: id, site_id: site_id}, step, user) do
    case Ash.get(Order, id, tenant: site_id, authorize?: false, load: [:lines]) do
      {:ok, order} -> OrderMoves.step(order, step, user)
      {:error, error} -> {:error, Refusal.sentence(error)}
    end
  end

  @doc "Takes the own step `step` of an order back."
  @spec step_back(String.t(), String.t(), map()) :: :ok | {:error, String.t()}
  def step_back(id, step, user) do
    with [%{site_id: site_id}] <- orders([id], user),
         {:ok, order} <- Ash.get(Order, id, tenant: site_id, authorize?: false),
         {:ok, _order} <-
           MishkaCommerce.step_order_back(order, step, Reader.acting(user, site_id)) do
      :ok
    else
      [] -> {:error, gettext("This order is not here any more.")}
      {:error, error} -> {:error, OrderMoves.refused(error)}
    end
  end
end
