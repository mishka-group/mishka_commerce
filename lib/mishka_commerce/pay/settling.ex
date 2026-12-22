# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Settling do
  @moduledoc """
  The gate between a payment and an order (`MishkaCommerce.Pay.settle/3`). It reads the checkout and the payment
  again, both locked, and compares every term the checkout was opened with. What the caller holds may be old, so
  only the two ids are taken from it.
  """

  require Ash.Query

  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Checkout, Dispute, Payment, Tenant}

  @doc "As `MishkaCommerce.Pay.settle/3`, without its telemetry."
  @spec settle(Checkout.t(), Payment.t(), String.t()) ::
          {:ok | :held | :waiting | :already, Checkout.t()} | {:error, atom()}
  def settle(%Checkout{} = checkout, %Payment{} = payment, order_id) do
    # An error as the answer of a transaction would undo the caller's own, so a refusal is carried in a tuple.
    decided =
      Ash.transaction([Checkout, Payment], fn -> {:said, locked(checkout, payment, order_id)} end)

    case decided do
      {:ok, {:said, answer}} -> answer
      {:error, _database} -> {:error, :not_written}
    end
  end

  # The checkout first and always, so two callers wait for each other and never both go on.
  defp locked(checkout, payment, order_id) do
    with {:ok, checkout} <- now(Checkout, checkout),
         {:ok, payment} <- now(Payment, payment),
         :ok <- same_terms(checkout, payment),
         :ok <- free_for(checkout, payment, order_id) do
      decide(checkout, payment, order_id)
    end
  end

  @doc "Whether the order of `checkout` is paid in full at this moment."
  @spec paid_in_full?(Checkout.t()) :: boolean()
  def paid_in_full?(%Checkout{} = checkout) do
    with %{state: :settled, payment_id: "" <> id} = checkout <-
           read(Checkout, checkout.id, checkout),
         %Payment{} = payment <- read(Payment, id, checkout) do
      same_terms(checkout, payment) == :ok and whole(payment) == :ok
    else
      _not_settled -> false
    end
  end

  defp now(resource, %{id: id} = row) do
    case read(resource, id, row, :for_update) do
      nil -> {:error, :gone}
      row -> {:ok, row}
    end
  end

  defp read(resource, id, %{site_id: site_id}, lock \\ nil) do
    Ash.get!(resource, id,
      tenant: site_id,
      authorize?: false,
      not_found_error?: false,
      lock: lock
    )
  end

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

  defp free_for(%{order_id: nil, payment_id: nil}, _payment, _order_id), do: :ok

  defp free_for(%{order_id: order_id, payment_id: id}, %{id: id}, order_id), do: :ok
  defp free_for(%{payment_id: id}, %{id: id}, _order_id), do: {:error, :another_order}
  defp free_for(_checkout, _payment, _order_id), do: {:error, :paid_twice}

  defp decide(%{state: :settled} = checkout, _payment, _order_id), do: {:already, checkout}

  defp decide(checkout, payment, order_id) do
    case standing(checkout, payment) do
      {:error, reason} -> {:error, reason}
      :settled -> {:ok, written(checkout, payment, order_id, :settled)}
      state -> {state, written(checkout, payment, order_id, state)}
    end
  end

  defp standing(%{by_hand: true}, %{status: :pending} = payment),
    do: undisputed(payment, :waiting)

  defp standing(%{hold: true}, %{status: :authorized} = payment), do: undisputed(payment, :held)

  defp standing(_checkout, payment) do
    with :ok <- whole(payment), do: :settled
  end

  # Paid, all of it taken, nothing given back and nobody disputing it.
  defp whole(%{status: :paid} = payment) do
    cond do
      not Decimal.eq?(payment.amount_refunded, 0) -> {:error, :refunded}
      not taken?(payment) -> {:error, :partly_taken}
      true -> undisputed(payment, :ok)
    end
  end

  defp whole(%{status: status}) when status in [:partially_refunded, :refunded],
    do: {:error, :refunded}

  defp whole(_payment), do: {:error, :not_paid}

  defp taken?(%{amount_captured: nil}), do: true
  defp taken?(%{amount_captured: taken, amount: amount}), do: Decimal.eq?(taken, amount)

  defp undisputed(%{disputed: true}, _answer), do: {:error, :disputed}

  # The message about a dispute can come before the payment is read again.
  defp undisputed(payment, answer) do
    disputed? =
      Dispute
      |> Ash.Query.filter(provider == ^payment.provider and payment_id == ^payment.provider_id)
      |> Ash.Query.filter(is_nil(status) or status != :won)
      |> Ash.exists?(tenant: payment.site_id, authorize?: false)

    if disputed?, do: {:error, :disputed}, else: answer
  end

  defp written(%{state: state, order_id: "" <> _} = checkout, _payment, _order_id, state),
    do: checkout

  defp written(checkout, payment, order_id, state) do
    scope = [tenant: checkout.site_id, authorize?: false]
    terms = %{state: state, payment_id: payment.id, order_id: order_id}

    Ash.update!(payment, %{order_id: order_id}, [action: :system_link_order] ++ scope)
    Ash.update!(checkout, terms, [action: :system_settle] ++ scope)
  end
end
