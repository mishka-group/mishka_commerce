# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Settling do
  @moduledoc """
  What a payment means for an order: `settle/3` for `MishkaCommerce.Pay.settle/3`, and `arrived/1` for each payment
  that is written. Both lock the attempts of the cart and then the payment, read them again and compare every term
  the attempt was opened with. What the caller holds may be old, so only its ids are used.

  A payment is born with a reason to look at it (`needs`), which only an order takes away. `arrived/1` makes the
  reason exact; a crash before it leaves `:no_order`, which is a notice too.
  """

  require Ash.Query

  alias MishkaCommerce.Money
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Checkout, Dispute, Moves, Payment, Tenant}

  @money [:paid, :authorized, :partially_refunded]
  @over [:failed, :canceled]

  @type order :: %{
          id: String.t(),
          cart_id: String.t(),
          cart_version: String.t(),
          total: Money.t()
        }

  @doc "As `MishkaCommerce.Pay.settle/3`, without its telemetry."
  @spec settle(Checkout.t(), Payment.t(), order()) ::
          {:ok | :held | :waiting | :already, Checkout.t()} | {:error, atom()}
  def settle(%Checkout{site_id: site_id} = checkout, %Payment{site_id: site_id} = payment, order) do
    decided =
      Moves.cart(site_id, checkout.cart_id, fn attempts ->
        with {[now], others} <- Enum.split_with(attempts, &(&1.id == checkout.id)),
             %Payment{} = payment <- payment(payment.id, site_id, :for_update) do
          now |> decide(others, payment, order) |> noted(now, others, payment)
        else
          _gone -> {:error, :gone}
        end
      end)

    case decided do
      {:ok, answer} -> answer
      :not_written -> {:error, :not_written}
    end
  end

  def settle(%Checkout{}, %Payment{}, _order), do: {:error, :another_store}

  @doc "Whether the order of `checkout` is paid in full at this moment."
  @spec paid_in_full?(Checkout.t()) :: boolean()
  def paid_in_full?(%Checkout{} = checkout) do
    with %{state: :settled, payment_id: "" <> id} = checkout <- Moves.now(checkout),
         %Payment{} = payment <- payment(id, checkout.site_id) do
      same_terms(checkout, payment) == :ok and whole(payment) == :ok
    else
      _not_settled -> false
    end
  end

  @doc """
  Says what a payment that was just written is: the money of an order to place, or why it is not. When it is the
  payment of an order that waits, and it failed, the attempt is closed and a person is told.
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
      :error -> needs(payment, :not_from_shop)
      nil -> needs(payment, :unknown_checkout)
    end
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
       when state in [:waiting, :held] and status in @over do
    {:ok, _closed} = Moves.move(checkout, :closed)
    needs(payment, :money_gone)
  end

  defp heard(_checkout, _others, %{order_id: "" <> _}), do: :ok

  defp heard(checkout, others, payment) do
    case verdict(checkout, others, payment) do
      :ok -> needs(payment, :no_order)
      {:error, reason} -> needs(payment, reason)
    end
  end

  defp needs(%{needs: reason}, reason), do: :ok

  defp needs(payment, reason) do
    Ash.update!(payment, %{needs: reason},
      action: :system_needs,
      tenant: payment.site_id,
      authorize?: false
    )

    :ok
  end

  # A refusal that is about the payment itself is written on it too, when no order has it and it is of this attempt.
  defp noted({:error, _reason} = refused, %{id: id} = checkout, others, payment)
       when payment.order_id == nil and payment.reference == id do
    :ok = heard(checkout, others, payment)
    refused
  end

  defp noted(answer, _checkout, _others, _payment), do: answer

  defp decide(checkout, others, payment, order) do
    with :ok <- linked(checkout, payment, order.id),
         :ok <- unless_settled(checkout),
         :ok <- not_given_back(payment),
         :ok <- verdict(checkout, others, payment),
         :ok <- same_order(checkout, order),
         {:ok, state} <- standing(checkout, payment) do
      written(checkout, others, payment, order.id, state)
    end
  end

  defp linked(%{order_id: nil}, %{order_id: nil}, _order_id), do: :ok
  defp linked(%{order_id: id, payment_id: payment}, %{order_id: id, id: payment}, id), do: :ok
  defp linked(_checkout, %{order_id: "" <> _}, _order_id), do: {:error, :another_order}
  defp linked(_checkout, _payment, _order_id), do: {:error, :paid_twice}

  defp unless_settled(%{state: :settled} = checkout), do: {:already, checkout}
  defp unless_settled(_checkout), do: :ok

  defp not_given_back(%{given_back_at: nil}), do: :ok
  defp not_given_back(_payment), do: {:error, :given_back}

  # Whether this payment can be the money of this attempt, whoever asks.
  defp verdict(checkout, others, payment) do
    with :ok <- same_terms(checkout, payment) do
      cond do
        checkout.order_id != nil and checkout.payment_id != payment.id -> {:error, :paid_twice}
        Enum.any?(others, & &1.order_id) -> {:error, :paid_twice}
        checkout.order_id == nil and not by_right?(checkout, payment) -> {:error, checkout.state}
        true -> :ok
      end
    end
  end

  # An attempt that was replaced or ended counts only when a person said so.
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

      payment.currency != checkout.currency ->
        {:error, :another_currency}

      Pay.amount(payment) != Checkout.total(checkout) ->
        {:error, :another_amount}

      true ->
        :ok
    end
  end

  # The order has to be the one the buyer was asked to pay: the same cart, as it was, for the same sum.
  defp same_order(checkout, order) do
    cond do
      order.cart_id != checkout.cart_id -> {:error, :another_cart}
      order.cart_version != checkout.cart_version -> {:error, :cart_changed}
      order.total != Checkout.total(checkout) -> {:error, :another_total}
      true -> :ok
    end
  end

  defp standing(%{by_hand: true}, %{status: :pending} = payment),
    do: undisputed(payment, :waiting)

  defp standing(%{hold: true}, %{status: :authorized} = payment), do: undisputed(payment, :held)
  defp standing(_checkout, payment), do: with(:ok <- whole(payment), do: {:ok, :settled})

  # Paid, all of it taken, nothing given back and nobody disputing it.
  defp whole(%{status: :paid} = payment) do
    cond do
      not Decimal.eq?(payment.amount_refunded, 0) -> {:error, :refunded}
      not taken?(payment) -> {:error, :partly_taken}
      true -> with({:ok, :paid} <- undisputed(payment, :paid), do: :ok)
    end
  end

  defp whole(%{status: status}) when status in [:partially_refunded, :refunded],
    do: {:error, :refunded}

  defp whole(_payment), do: {:error, :not_paid}

  defp taken?(%{amount_captured: nil}), do: true
  defp taken?(%{amount_captured: taken, amount: amount}), do: Decimal.eq?(taken, amount)

  defp undisputed(%{disputed: true}, _state), do: {:error, :disputed}

  # The message about a dispute can come before the payment is read again.
  defp undisputed(payment, state) do
    disputed? =
      Dispute
      |> Ash.Query.filter(provider == ^payment.provider and payment_id == ^payment.provider_id)
      |> Ash.Query.filter(is_nil(status) or status != :won)
      |> Ash.exists?(tenant: payment.site_id, authorize?: false)

    if disputed?, do: {:error, :disputed}, else: {:ok, state}
  end

  defp written(
         %{state: state, order_id: "" <> _} = checkout,
         _others,
         _payment,
         _order_id,
         state
       ),
       do: {state, checkout}

  defp written(checkout, others, payment, order_id, state) do
    :ok = supersede(others)

    Ash.update!(payment, %{order_id: order_id},
      action: :system_link_order,
      tenant: checkout.site_id,
      authorize?: false
    )

    {:ok, moved} = Moves.move(checkout, state, %{payment_id: payment.id, order_id: order_id})
    {if(state == :settled, do: :ok, else: state), moved}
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

  defp checkout(id, site_id),
    do: Ash.get!(Checkout, id, tenant: site_id, authorize?: false, not_found_error?: false)

  defp payment(id, site_id, lock \\ nil) do
    Ash.get!(Payment, id,
      tenant: site_id,
      authorize?: false,
      not_found_error?: false,
      lock: lock
    )
  end
end
