# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.OrderMoves do
  @moduledoc """
  What the pages Orders and One order do to orders: the next step, a hold, the answer about a risk, and each one's Undo. One, or up
  to a hundred at once.

  Every order is read again as the person who pressed and changed in its own store, so a master on All stores moves each row
  where it lives. One that is refused stops no other, and a toast says how many were left and why.

  An Undo (`take_back/2`) takes back only the step its own press reached: an order somebody moved since stays.

  ## From the table

  The bulk actions of `MishkaCommerce.Orders.Fragments.OrderTable` hand the page `{:orders_picked, :pack | :slips, ids}`, with the ids
  of the rows the filters find when every row is picked, or `{:orders_picked, move, :too_many}`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias AshStateMachine.Errors.NoMatchingTransition
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Orders
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Permissions
  alias MishkaCommerceWeb.Shared.Refusal
  alias MishkaGervaz.Table.Web.{DataLoader, Events}
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.Socket

  @most 100

  @doc "Whether `user` holds a permission of what is done to an order (`MishkaCommerce.Permissions`)."
  @spec may?(map() | nil, atom()) :: boolean()
  def may?(user, what),
    do: AccessPermissions.match?(user, %{}, permissions: Permissions.names(what))

  ## For the table

  @doc false
  def picked_pack(ids, state), do: picked(:pack, ids, state)
  @doc false
  def picked_slips(ids, state), do: picked(:slips, ids, state)

  defp picked(move, ids, state) do
    ids = few(shown(ids, state))
    send(self(), {:orders_picked, move, ids})
    {:ok, if(move == :slips or ids == :too_many, do: state, else: Events.clear_selection(state))}
  end

  @doc "How many of the ticked orders can be packed now. `nil` when none is ticked, or more than one press may change."
  @spec packable(map()) :: non_neg_integer() | nil
  def packable(%{current_user: user} = state) do
    case ticked(state) do
      ids when is_list(ids) and ids != [] ->
        Enum.count(read(ids, user), &packable?/1)

      _none_or_too_many ->
        nil
    end
  end

  defp ticked(%{select_all?: true, excluded_ids: but} = state),
    do: {:all_except, MapSet.to_list(but)} |> shown(state) |> few()

  defp ticked(%{selected_ids: ids}), do: ids |> MapSet.to_list() |> few()

  @doc "What the bar of the ticked orders says about them."
  @spec picked_note(map()) :: String.t() | nil
  def picked_note(state) do
    case {packable(state), ticked(state)} do
      {nil, _none} -> nil
      {0, _ids} -> gettext("None of them can be packed now: packed already, on hold or not paid.")
      {all, ids} when length(ids) == all -> gettext("All of them can be packed.")
      {some, _ids} -> can_be_packed(some)
    end
  end

  defp can_be_packed(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} of them can be packed now.}}\n* {{{$count} of them can be packed now.}}",
      count: count
    )
  end

  defp few(ids) when length(ids) > @most, do: :too_many
  defp few(ids), do: ids

  defp shown(ids, _state) when is_list(ids), do: ids
  defp shown(:all, state), do: shown({:all_except, []}, state)

  defp shown({:all_except, but}, %{current_user: user} = state) do
    state
    |> DataLoader.read_query()
    |> Ash.Query.unset([:load])
    |> Ash.Query.filter(id not in ^but)
    |> Ash.Query.select([:id, :site_id])
    |> Ash.Query.limit(@most + 1)
    |> Ash.Query.for_read(
      Reader.action(user.site_id, :read, :master_read),
      %{},
      Reader.opts(user)
    )
    |> Ash.read!()
    |> Enum.map(& &1.id)
  end

  @doc """
  The orders a plugin's bulk action was pressed for, as the bar of picked rows sends them: the ticked ones `user` may read. "Every row"
  is every one the page shows, at most #{@most}.
  """
  @spec picked_ids(map(), map()) :: [String.t()] | :too_many
  def picked_ids(%{"all" => true}, _user), do: :too_many

  def picked_ids(%{"ids" => ids}, user) when is_list(ids) do
    ids = for id <- ids, {:ok, id} <- [Ecto.UUID.cast(id)], do: id
    if length(ids) > @most, do: :too_many, else: ids |> read(user) |> Enum.map(& &1.id)
  end

  def picked_ids(_none, _user), do: []

  @doc "What is said when more rows are picked than one press may change."
  @spec too_many() :: String.t()
  def too_many do
    gettext(
      ".input {$most :number}\n.match $most\none {{That is more than {$most} order. Pick up to {$most} at once: narrow the list with a filter, or tick them.}}\n* {{That is more than {$most} orders. Pick up to {$most} at once: narrow the list with a filter, or tick them.}}",
      most: @most
    )
  end

  ## Many at once

  @doc "Marks the orders `ids` as packed, and says how many were and how many were not."
  @spec pack(Socket.t(), [String.t()] | :too_many) :: Socket.t()
  def pack(socket, :too_many), do: Toast.push(socket, :warn, too_many())

  def pack(%{assigns: %{current_user: user}} = socket, ids) do
    orders = read(ids, user)

    done =
      for order <- orders, match?({:ok, _order}, packed(order, user)), do: order.id

    socket
    |> said(length(done), length(ids) - length(done), done)
  end

  defp packed(order, user) do
    if packable?(order) do
      MishkaCommerce.move_order(
        order,
        "packed",
        %{words: gettext("Marked from the list of orders")},
        tenant: order.site_id,
        actor: user
      )
    else
      :skipped
    end
  end

  defp packable?(%{state: :open, stage: :paid, payment_state: state} = order),
    do:
      state != :refunded and Path.cleared?(order) and match?(%{key: "packed"}, Orders.next(order))

  defp packable?(_order), do: false

  defp said(socket, 0, _left, _none),
    do:
      Toast.push(
        socket,
        :warn,
        gettext("None of them was marked: packed already, on hold or not paid.")
      )

  defp said(socket, count, 0, ids),
    do: Toast.push(socket, :ok, packed_words(count), undo: {:orders_unpack, ids})

  defp said(socket, count, left, ids) do
    words = packed_words(count) <> " " <> skipped(left)
    Toast.push(socket, :ok, words, undo: {:orders_unpack, ids}, ms: 9_000)
  end

  defp packed_words(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} order marked as packed. It waits for the courier.}}\n* {{{$count} orders marked as packed. They wait for the courier.}}",
      count: count
    )
  end

  defp skipped(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} was skipped: packed already, on hold or not paid.}}\n* {{{$count} were skipped: packed already, on hold or not paid.}}",
      count: count
    )
  end

  @doc "Takes the packing of `ids` back. An order that went on since stays where it is."
  @spec unpack(Socket.t(), [String.t()]) :: Socket.t()
  def unpack(%{assigns: %{current_user: user}} = socket, ids) do
    back =
      for order <- read(ids, user),
          {:ok, _order} <- [
            MishkaCommerce.step_order_back(order, "packed", tenant: order.site_id, actor: user)
          ],
          do: order.id

    case length(ids) - length(back) do
      0 -> Toast.push(socket, :info, gettext("Taken back. They are to pack again."))
      left -> Toast.push(socket, :warn, stayed(left))
    end
  end

  defp stayed(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} order went on since, so it stays as it is.}}\n* {{{$count} orders went on since, so they stay as they are.}}",
      count: count
    )
  end

  @doc "The orders of `ids` that `user` may read, with their lines."
  @spec read([String.t()], map()) :: [struct()]
  def read(ids, user) do
    Order
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.load([:lines])
    |> Ash.Query.for_read(
      Reader.action(user.site_id, :read, :master_read),
      %{},
      Reader.opts(user)
    )
    |> Ash.read!()
  end

  ## One order

  @typedoc "What a press did: the words of its toast, and what its Undo takes back."
  @type outcome :: {:ok, String.t(), keyword()} | {:error, String.t()}

  @doc "Moves `order` to the step `to`, as `user`."
  @spec step(struct(), String.t(), map()) :: outcome()
  def step(order, to, user) do
    case MishkaCommerce.move_order(order, to, opts(order, user)) do
      {:ok, %{__metadata__: %{moved: _step}} = now} ->
        {:ok, stands(now, to), undo: {:order_step, to}}

      {:ok, _there_already} ->
        {:ok, faster(order), []}

      {:error, error} ->
        {:error, refused(error)}
    end
  end

  defp faster(%{number: number}),
    do: gettext("Somebody was faster: {$number} is at that step already.", number: number)

  @doc "Why a press was refused, for a toast. That somebody else changed the order meanwhile is said as that."
  @spec refused(term()) :: String.t()
  def refused(%{errors: errors} = error) when is_list(errors) do
    if Enum.any?(errors, &is_struct(&1, NoMatchingTransition)),
      do:
        gettext(
          "Somebody changed this order meanwhile, so nothing was done. You see it as it is now."
        ),
      else: Refusal.sentence(error)
  end

  def refused(error), do: Refusal.sentence(error)

  defp stands(%{number: number} = order, "packed") do
    if Path.pickup?(order),
      do: gettext("{$number} is ready. The buyer can pick it up.", number: number),
      else: gettext("{$number} is packed. It waits for the courier.", number: number)
  end

  defp stands(%{number: number}, "shipped"),
    do: gettext("{$number} is on its way.", number: number)

  defp stands(%{number: number} = order, "delivered") do
    if Path.pickup?(order),
      do: gettext("{$number} is handed over. This order is done.", number: number),
      else: gettext("{$number} is delivered. This order is done.", number: number)
  end

  defp stands(%{number: number} = order, key) do
    label = Enum.find_value(Orders.path(order), key, &if(&1.key == key, do: &1.label))
    gettext("{$number} is at the step {$step} now.", number: number, step: label)
  end

  @doc "Lets an order on hold go on."
  @spec release(struct(), map()) :: outcome()
  def release(%{hold_reason: reason, held_for: held_for} = order, user) do
    case MishkaCommerce.release_order(order, opts(order, user)) do
      {:ok, _now} ->
        {:ok, gettext("{$number} goes on. The hold is off.", number: order.number),
         undo: {:order_release, held_for, reason}}

      {:error, error} ->
        {:error, refused(error)}
    end
  end

  @doc "Puts the order on hold, for the reason `why`."
  @spec hold(struct(), String.t(), map()) :: outcome()
  def hold(order, why, user) do
    case MishkaCommerce.hold_order(order, why, opts(order, user)) do
      {:ok, _now} ->
        {:ok,
         gettext("{$number} is on hold. Nobody can pack or send it until you release it.",
           number: order.number
         ), undo: :order_hold}

      {:error, error} ->
        {:error, refused(error)}
    end
  end

  @doc "Says that the risk of the payment was looked at and is fine."
  @spec fine(struct(), map()) :: outcome()
  def fine(order, user) do
    case MishkaCommerce.answer_order_risk(order, opts(order, user)) do
      {:ok, _now} ->
        {:ok, gettext("Noted: the payment of {$number} is fine.", number: order.number),
         undo: :order_risk}

      {:error, error} ->
        {:error, refused(error)}
    end
  end

  @doc "Takes back what a press did, or says why it stays."
  @spec take_back(term(), struct(), map()) :: :ok | {:error, String.t()}
  def take_back(undo, order, user) do
    case back(undo, order, opts(order, user)) do
      {:ok, _now} -> :ok
      {:error, error} -> {:error, refused(error)}
    end
  end

  defp back({:order_step, step}, order, opts),
    do: MishkaCommerce.step_order_back(order, step, opts)

  defp back({:order_release, :risk, _reason}, order, opts),
    do: MishkaCommerce.hold_order_for_risk(order, opts)

  defp back({:order_release, _person, reason}, order, opts),
    do: MishkaCommerce.hold_order(order, reason || gettext("On hold again"), opts)

  defp back(:order_hold, order, opts), do: MishkaCommerce.release_order(order, opts)
  defp back(:order_risk, order, opts), do: MishkaCommerce.look_at_order_risk_again(order, opts)

  defp opts(%{site_id: site_id}, user), do: [tenant: site_id, actor: user]
end
