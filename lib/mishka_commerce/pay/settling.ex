# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Settling do
  @moduledoc """
  What a payment means for an order: `settle/3` for `MishkaCommerce.Pay.settle/3`, and `arrived/1` for each payment
  that is written. Both lock the attempts of the cart and then the payments (`MishkaCommerce.Pay.Moves`), read them
  again and compare every term the attempt was opened with. What the caller holds may be old, so only its ids are used.

  A payment is born with a reason to look at it (`needs`), which only an order takes away. `arrived/1` makes the
  reason exact; a crash before it leaves `:no_order`, which is a notice too.

  What the comparing keeps to:

    * The attempts, and the payments of the order, are locked in the order of their ids. An order that costs nothing has no
      payment, and is settled by the same rules but for those about one.
    * An attempt that pays the rest of an order was asked for less than the order cost when it was placed.
    * An attempt that was replaced or ended counts only when a person said so.
    * Nothing pays an order that was cancelled, whoever accepts it. The payment keeps which order it came for.
    * The order has to be the one the buyer was asked to pay: the same cart, as it was, for the same sum. One that was
      there already may cost something else by now, and takes the money only while it owes it. That it owes nothing any
      more only its own total says (`:paid_twice`).
    * A refusal that is about the payment itself is written on it too, when no order has it and it is of this attempt.
    * Once the order is there its money counts for what came of it, and `figures/3` says what went back or is missing. A
      store may take less than it held: the bank lets the rest go, and the order owes the rest.
  """

  require Ash.Query

  alias MishkaCommerce.{Amount, Pay}
  alias MishkaCommerce.Pay.{Checkout, Dispute, Figures, Moves, Payment, Tenant}

  @money [:paid, :authorized, :partially_refunded]
  @over [:failed, :canceled]
  @waits [:waiting, :held]

  @type order :: %{
          id: String.t(),
          cart_id: String.t(),
          cart_version: String.t(),
          total: Money.t()
        }

  @type answer ::
          {:ok | :part | :held | :waiting | :already, Checkout.t()} | {:error, atom()}

  @doc "As `MishkaCommerce.Pay.settle/3`, without its telemetry."
  @spec settle(Checkout.t(), Payment.t() | nil, order()) :: answer()
  def settle(%Checkout{site_id: site_id} = checkout, %Payment{site_id: site_id} = payment, order) do
    in_cart(checkout, fn now, others ->
      case locked(payment.id, order.id, site_id) do
        {%Payment{} = payment, of_order} ->
          now
          |> decide(others, payment, order, of_order)
          |> noted(now, others, payment)

        {nil, _of_order} ->
          {:error, :gone}
      end
    end)
  end

  def settle(%Checkout{}, %Payment{}, _order), do: {:error, :another_store}

  def settle(%Checkout{total: total} = checkout, nil, order) do
    if Money.zero?(total),
      do: in_cart(checkout, &free(&1, &2, order)),
      else: {:error, :not_paid}
  end

  defp in_cart(checkout, fun) do
    decided =
      Moves.cart(checkout.site_id, checkout.cart_id, fn attempts ->
        case Enum.split_with(attempts, &(&1.id == checkout.id)) do
          {[now], others} -> fun.(now, others)
          {[], _others} -> {:error, :gone}
        end
      end)

    case decided do
      {:ok, answer} -> answer
      :not_written -> {:error, :not_written}
    end
  end

  defp locked(id, order_id, site_id) do
    {[payment], of_order} =
      Payment
      |> Ash.Query.filter(id == ^id or order_id == ^order_id)
      |> Ash.Query.sort(id: :asc)
      |> Ash.Query.lock(:for_update)
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Enum.split_with(&(&1.id == id))
      |> then(fn
        {[], of_order} -> {[nil], of_order}
        found -> found
      end)

    {payment, of_order}
  end

  defp free(%{state: :settled, order_id: id} = checkout, _others, %{id: id}),
    do: {:already, checkout}

  defp free(%{order_id: "" <> _}, _others, _order), do: {:error, :another_order}

  defp free(checkout, others, order) do
    cond do
      checkout.ended_order_id != nil ->
        {:error, :order_ended}

      Enum.any?(others, & &1.order_id) ->
        {:error, :paid_twice}

      not Moves.payable?(checkout) ->
        {:error, checkout.state}

      true ->
        with :ok <- same_order(checkout, order),
             do: moved(checkout, others, order.id, nil, {:settled, :ok})
    end
  end

  @doc "Whether the order of `checkout` is paid in full at this moment."
  @spec paid_in_full?(Checkout.t()) :: boolean()
  def paid_in_full?(%Checkout{} = checkout) do
    case Moves.now(checkout) do
      %{state: :settled, total: total} = now -> Money.zero?(total) or full?(figures(now))
      _not_settled -> false
    end
  end

  defp figures(checkout),
    do: Figures.of(checkout.site_id, checkout.order_id, asked(checkout), checkout.key_set)

  defp asked(%{for_order_id: nil, total: total}), do: total

  defp asked(%{order_id: order_id, site_id: site_id} = checkout) do
    first =
      Checkout
      |> Ash.Query.filter(order_id == ^order_id and is_nil(for_order_id))
      |> Ash.read_one!(tenant: site_id, authorize?: false)

    (first || checkout).total
  end

  defp full?(figures) do
    Enum.all?([figures.owed, figures.refunded, figures.going_back], &Money.zero?/1) and
      not figures.disputed
  end

  @doc """
  Says what a payment that was just written is: the money of an order to place, or why it is not. When it is the
  payment of an order that waits, and it failed, the attempt is closed and a person is told.

  One that names no attempt of this store and has no order here was made elsewhere with the same keys.
  """
  @spec arrived(Payment.t()) :: :ok
  def arrived(%Payment{} = payment) do
    with {:ok, id} <- Ecto.UUID.cast(payment.reference || ""),
         %Checkout{} = checkout <- checkout(id, payment.site_id) do
      {:ok, :ok} =
        Moves.cart(payment.site_id, checkout.cart_id, fn attempts ->
          {[now], others} = Enum.split_with(attempts, &(&1.id == id))
          heard(now, others, payment(payment.id, payment.site_id, :for_update))
        end)

      :ok
    else
      _no_attempt -> stranger(payment)
    end
  end

  defp stranger(%{order_id: nil, late_order_id: nil} = payment),
    do: needs(payment, :not_from_shop)

  defp stranger(_of_an_order), do: :ok

  @doc """
  The gate said that the order of `payment` owes nothing any more, which only the order's own total tells. Whoever wrote
  the order took everything of its transaction back, so the notice is written here, after it.
  """
  @spec not_owed(Payment.t()) :: :ok
  def not_owed(%Payment{site_id: site_id} = payment) do
    with %Checkout{} = checkout <- checkout(payment.reference, site_id) do
      {:ok, :ok} =
        Moves.cart(site_id, checkout.cart_id, fn attempts ->
          now = Enum.find(attempts, &(&1.id == checkout.id))
          unowed(now, payment(payment.id, site_id, :for_update))
        end)
    end

    :ok
  end

  defp unowed(%{state: :closed}, %{order_id: "" <> _} = payment) do
    _written = write(payment, :system_unlink_order, %{})
    :ok
  end

  defp unowed(%{for_order_id: "" <> _}, %{order_id: nil} = payment),
    do: needs(payment, :paid_twice)

  defp unowed(_checkout, _payment), do: :ok

  @doc """
  The order `order_id` is cancelled: nothing of its cart can be paid any more, and what is waited for by hand is no money of
  the order. Call it in the transaction that ends the order, which holds the order's row. The job ends the pages.
  """
  @spec order_ended(String.t(), String.t()) :: :ok
  def order_ended(site_id, order_id) do
    carts =
      Checkout
      |> Ash.Query.filter(order_id == ^order_id or for_order_id == ^order_id)
      |> Ash.Query.select([:cart_id])
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Enum.map(& &1.cart_id)
      |> Enum.uniq()
      |> Enum.sort()

    for cart_id <- carts,
        do: {:ok, :ok} = Moves.cart(site_id, cart_id, &ended(&1, order_id))

    :ok
  end

  @doc """
  Whoever wrote the order of `payment` found it cancelled, though its attempt did not say so: it was opened after the
  cancel. Written after their transaction, as `not_owed/1`.
  """
  @spec came_late(Payment.t()) :: :ok
  def came_late(%Payment{site_id: site_id} = payment) do
    with %Checkout{} = checkout <- checkout(payment.reference, site_id) do
      {:ok, :ok} =
        Moves.cart(site_id, checkout.cart_id, fn attempts ->
          order_id = checkout.for_order_id || Enum.find_value(attempts, & &1.order_id)
          :ok = ended(attempts, order_id)
          now = attempts |> Enum.find(&(&1.id == checkout.id)) |> Moves.now()
          heard(now, [], payment(payment.id, site_id, :for_update))
        end)
    end

    :ok
  end

  defp ended(attempts, order_id) do
    :ok = supersede(attempts)
    waited = Enum.filter(attempts, &(&1.state == :waiting))
    for attempt <- waited, do: {:ok, _closed} = Moves.move(attempt, :closed)

    for %{ended_order_id: nil} = attempt <- attempts,
        do: :ok = Moves.note(attempt, :system_order_ended, %{ended_order_id: order_id})

    for %{payment_id: "" <> id, site_id: site_id} <- waited,
        do: id |> payment(site_id, :for_update) |> late(order_id)

    :ok
  end

  defp late(%{needs: :order_ended}, _order_id), do: :ok

  defp late(payment, order_id) do
    _written = write(payment, :system_order_ended, %{late_order_id: order_id})
    :ok
  end

  @doc "Whether `checkout` has its money on it, that no order took yet and nobody gives back."
  @spec money_on?(Checkout.t()) :: boolean()
  def money_on?(%Checkout{id: id, site_id: site_id}) do
    Payment
    |> Ash.Query.filter(
      reference == ^id and needs == :no_order and is_nil(given_back_at) and status in ^@money
    )
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  defp heard(%{state: state} = checkout, _others, %{order_id: "" <> _, status: status} = payment)
       when state in @waits and status in @over do
    {:ok, _closed} = Moves.move(checkout, :closed, %{}, from: @waits)
    needs(payment, :money_gone)
  end

  defp heard(%{ended_order_id: "" <> order_id, state: state}, _others, payment)
       when state != :settled or payment.order_id == nil,
       do: late(payment, order_id)

  defp heard(_checkout, _others, %{order_id: "" <> _}), do: :ok

  defp heard(%{for_order_id: "" <> _}, _others, %{needs: :paid_twice}), do: :ok

  defp heard(checkout, others, payment) do
    case verdict(checkout, others, payment) do
      :ok -> needs(payment, :no_order)
      {:error, reason} -> needs(payment, reason)
    end
  end

  defp needs(%{needs: reason}, reason), do: :ok

  defp needs(payment, reason) do
    _written = write(payment, :system_needs, %{needs: reason})
    :ok
  end

  defp noted({:error, _reason} = refused, %{id: id} = checkout, others, payment)
       when payment.order_id == nil and payment.reference == id do
    :ok = heard(checkout, others, payment)
    refused
  end

  defp noted(answer, _checkout, _others, _payment), do: answer

  defp decide(checkout, others, payment, order, of_order) do
    with :ok <- linked(checkout, payment, order.id),
         :ok <- unless_settled(checkout),
         :ok <- not_given_back(payment),
         :ok <- not_ended(checkout),
         :ok <- verdict(checkout, others, payment),
         :ok <- same_order(checkout, order),
         {:ok, stands} <- standing(checkout, payment),
         :ok <- owed(checkout, order, of_order) do
      moved(checkout, others, order.id, payment, stands)
    end
  end

  defp linked(%{order_id: nil}, %{order_id: nil}, _order_id), do: :ok
  defp linked(%{order_id: id, payment_id: payment}, %{order_id: id, id: payment}, id), do: :ok
  defp linked(_checkout, %{order_id: "" <> _}, _order_id), do: {:error, :another_order}
  defp linked(_checkout, _payment, _order_id), do: {:error, :paid_twice}

  defp unless_settled(%{state: :settled} = checkout), do: {:already, checkout}
  defp unless_settled(_checkout), do: :ok

  defp not_ended(%{ended_order_id: nil}), do: :ok
  defp not_ended(_cancelled), do: {:error, :order_ended}

  defp not_given_back(%{given_back_at: nil}), do: :ok
  defp not_given_back(_payment), do: {:error, :given_back}

  defp verdict(checkout, others, payment) do
    with :ok <- same_terms(checkout, payment) do
      cond do
        checkout.order_id != nil and checkout.payment_id == payment.id -> :ok
        checkout.order_id != nil -> {:error, :paid_twice}
        checkout.for_order_id == nil and Enum.any?(others, & &1.order_id) -> {:error, :paid_twice}
        not by_right?(checkout, payment) -> {:error, checkout.state}
        true -> :ok
      end
    end
  end

  defp by_right?(checkout, payment), do: Moves.payable?(checkout) or payment.accepted_at != nil

  defp same_terms(checkout, payment) do
    cond do
      payment.site_id != checkout.site_id ->
        {:error, :another_store}

      payment.reference != checkout.id ->
        {:error, :another_checkout}

      payment.provider != checkout.provider ->
        {:error, :another_provider}

      payment.key_set != checkout.key_set ->
        {:error, :another_key_set}

      payment.tenant != Tenant.name(checkout.site_id, checkout.key_set) ->
        {:error, :another_key_set}

      payment.currency != to_string(checkout.total.currency) ->
        {:error, :another_currency}

      not Amount.same?(Pay.amount(payment), checkout.total) ->
        {:error, :another_amount}

      true ->
        :ok
    end
  end

  defp same_order(%{order_id: "" <> _}, _order), do: :ok

  defp same_order(%{for_order_id: "" <> _ = id}, order),
    do: if(order.id == id, do: :ok, else: {:error, :another_order})

  defp same_order(checkout, order) do
    cond do
      order.cart_id != checkout.cart_id -> {:error, :another_cart}
      order.cart_version != checkout.cart_version -> {:error, :cart_changed}
      not Amount.same?(order.total, checkout.total) -> {:error, :another_total}
      true -> :ok
    end
  end

  defp owed(%{state: state, order_id: "" <> _}, _order, _of_order) when state in @waits, do: :ok
  defp owed(%{order_id: nil, for_order_id: nil}, _order, _of_order), do: :ok

  defp owed(checkout, %{total: total}, of_order) do
    cond do
      total.currency != checkout.total.currency -> {:error, :another_currency}
      Amount.compare(with_it(of_order, checkout.total), total) == :gt -> {:error, :paid_twice}
      true -> :ok
    end
  end

  defp with_it(of_order, asked) do
    of_order
    |> Enum.map(&Money.sub!(Figures.taken(&1), Pay.refunded(&1)))
    |> Enum.reduce(asked, &Money.add!/2)
  end

  @doc """
  Whether an order can be made of `payment` as its money stands. It cannot while a bank asks for it back, or when a part
  was given back or never taken: only the provider's next word changes that.
  """
  @spec counts?(Checkout.t(), Payment.t()) :: boolean()
  def counts?(checkout, payment), do: match?({:ok, _stands}, standing(checkout, payment))

  defp standing(%{by_hand: true} = checkout, %{status: :pending} = payment),
    do: undisputed(checkout, payment, {:waiting, :waiting})

  defp standing(%{hold: true} = checkout, %{status: :authorized} = payment),
    do: undisputed(checkout, payment, {:held, :held})

  defp standing(%{order_id: "" <> _}, payment) do
    case {Money.positive?(Figures.taken(payment)), whole(payment)} do
      {true, :ok} -> {:ok, {:settled, :ok}}
      {true, _not_all_of_it} -> {:ok, {:settled, :part}}
      {false, _nothing} -> {:error, :not_paid}
    end
  end

  defp standing(%{hold: true}, payment) do
    case whole(payment) do
      :ok -> {:ok, {:settled, :ok}}
      {:error, :partly_taken} -> part(payment)
      refused -> refused
    end
  end

  defp standing(_checkout, payment),
    do: with(:ok <- whole(payment), do: {:ok, {:settled, :ok}})

  defp part(payment) do
    if Money.positive?(Figures.taken(payment)) and not disputed?(payment),
      do: {:ok, {:settled, :part}},
      else: {:error, :partly_taken}
  end

  defp whole(%{status: :paid} = payment) do
    cond do
      not Decimal.eq?(payment.amount_refunded, 0) -> {:error, :refunded}
      not taken?(payment) -> {:error, :partly_taken}
      disputed?(payment) -> {:error, :disputed}
      true -> :ok
    end
  end

  defp whole(%{status: status}) when status in [:partially_refunded, :refunded],
    do: {:error, :refunded}

  defp whole(_payment), do: {:error, :not_paid}

  defp taken?(%{amount_captured: nil}), do: true
  defp taken?(%{amount_captured: taken, amount: amount}), do: Decimal.eq?(taken, amount)

  defp undisputed(%{order_id: "" <> _}, _payment, stands), do: {:ok, stands}

  defp undisputed(_checkout, payment, stands),
    do: if(disputed?(payment), do: {:error, :disputed}, else: {:ok, stands})

  @doc "Whether a buyer's bank asks for the payment back, or did and won."
  @spec disputed?(Payment.t()) :: boolean()
  def disputed?(%{disputed: true}), do: true

  # The message about a dispute can come before the payment is read again.
  def disputed?(payment) do
    Dispute
    |> Ash.Query.filter(provider == ^payment.provider and payment_id == ^payment.provider_id)
    |> Ash.Query.filter(is_nil(status) or status != :won)
    |> Ash.exists?(tenant: payment.site_id, authorize?: false)
  end

  defp moved(
         %{state: state, order_id: "" <> _} = checkout,
         _others,
         _order_id,
         _payment,
         {state, said}
       ),
       do: {said, checkout}

  defp moved(checkout, others, order_id, payment, {state, said}) do
    :ok = supersede(others)
    if payment, do: write(payment, :system_link_order, %{order_id: order_id})

    {:ok, moved} =
      Moves.move(checkout, state, %{payment_id: payment && payment.id, order_id: order_id})

    {said, moved}
  end

  @doc "Ends the attempts that can still be paid, in the lock of their cart. The job ends their pages."
  @spec supersede([Checkout.t()]) :: :ok
  def supersede(attempts) do
    for %{checkout_id: page} = attempt <- attempts, Moves.payable?(attempt) do
      {:ok, _ended} = Moves.move(attempt, :superseded)
      :ok = Moves.close_later(attempt, page)
    end

    :ok
  end

  @doc "Writes one of the system's notes on a payment."
  @spec write(Payment.t(), atom(), map()) :: Payment.t()
  def write(payment, action, input) do
    Ash.update!(payment, input, action: action, tenant: payment.site_id, authorize?: false)
  end

  @doc "Runs `fun` with the payment as it is now, under its lock, in a transaction, and answers what it says."
  @spec locked(Payment.t(), (Payment.t() -> answer)) :: answer when answer: term()
  def locked(%{id: id, site_id: site_id}, fun) do
    {:ok, {:said, answer}} =
      Ash.transaction(Payment, fn ->
        answer = id |> payment(site_id, :for_update) |> fun.()
        {:said, answer}
      end)

    answer
  end

  @doc """
  Writes when the job comes back to `payment` (`MishkaCommerce.Pay.Driving`), unless the provider's word came
  meanwhile and set another time. Nobody is told: nothing a person sees changed.
  """
  @spec driven(Payment.t(), map()) :: :ok
  def driven(%{id: id, drive_at: seen} = payment, attrs) do
    Payment
    |> Ash.Query.filter(id == ^id)
    |> since(seen)
    |> Ash.bulk_update!(:system_driven, attrs,
      tenant: payment.site_id,
      authorize?: false,
      strategy: :atomic,
      return_errors?: true,
      notify?: false
    )

    :ok
  end

  defp since(query, nil), do: Ash.Query.filter(query, is_nil(drive_at))
  defp since(query, seen), do: Ash.Query.filter(query, drive_at == ^seen)

  @doc "The attempt `id` of the store, or nil."
  @spec checkout(String.t(), String.t()) :: Checkout.t() | nil
  def checkout(id, site_id),
    do: Ash.get!(Checkout, id, tenant: site_id, authorize?: false, not_found_error?: false)

  @doc "The payment `id` of the store as it is now, locked when asked, or nil."
  @spec payment(String.t(), String.t(), atom() | nil) :: Payment.t() | nil
  def payment(id, site_id, lock \\ nil) do
    Ash.get!(Payment, id,
      tenant: site_id,
      authorize?: false,
      not_found_error?: false,
      lock: lock
    )
  end
end
