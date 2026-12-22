# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Refunding do
  @moduledoc """
  Never gives back more than was taken. Each refund is written on its payment, under the payment's lock, before the
  provider is asked, and what is written counts: two refunds at once cannot both have the last of the money. The
  provider's own check is only the second guard.

  A refund goes through three states, by its reference: `asked`; `sent`, when the provider said yes; and `seen`, when an
  answer the provider was asked for later was written, so its sum has the refund (`seen/1`). The first two are counted
  beside the provider's sum. When it says no, the refund is forgotten. When nobody knows, because it did not answer, it
  stays `asked`: the same reference is sent again and is the same refund there.

  Only an answer that says for certain that nothing moved counts as a no. Any other leaves it open whether the money
  went back.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Money
  alias MishkaCommerce.Pay.{Figures, GoingBack, Payment, Settling, Tending}
  alias MishkaPay.Errors.{Declined, Invalid, MissingCredentials, Rejected, Unsupported}

  @doc """
  Writes that `money` is asked to be given back as `reference`. `{:ask, minor}` lets the provider be asked, and
  `{:done, refund}` is a refund that was made before.
  """
  @spec ask(Payment.t(), Money.t() | :all, String.t()) ::
          {:ask, pos_integer()} | {:done, MishkaPay.Refund.t()} | {:error, String.t()}
  def ask(payment, money, reference) do
    locked(payment, fn now ->
      case {GoingBack.find(now, reference), amount(now, money)} do
        {nil, {:ok, minor}} ->
          asked(now, reference, minor)

        {%{minor: had} = kept, _any} when money == :all or had == money.minor ->
          again(now, kept)

        {%{}, _another} ->
          {:error, gettext("This refund was asked for with another amount.")}

        {nil, {:error, sentence}} ->
          {:error, sentence}
      end
    end)
  end

  defp amount(%{needs: :not_from_shop}, _money),
    do: {:error, gettext("This payment was not made in this store.")}

  defp amount(payment, :all), do: fits(payment, Figures.left(payment))

  defp amount(%{currency: currency} = payment, %Money{currency: currency, minor: minor}),
    do: fits(payment, minor)

  defp amount(_payment, _money),
    do: {:error, gettext("Money goes back in the currency it was paid in.")}

  defp fits(payment, minor) do
    left = Figures.left(payment)

    cond do
      left == 0 -> {:error, gettext("Nothing is left to give back.")}
      minor < 1 -> {:error, gettext("Say how much to give back.")}
      minor > left -> {:error, too_much(left, payment.currency)}
      true -> {:ok, minor}
    end
  end

  defp too_much(left, currency) do
    {:ok, left} = Money.new(left, currency)
    gettext("Only {$left} is left to give back.", left: Money.format(left))
  end

  defp asked(payment, reference, minor) do
    write(payment, reference, %{minor: minor})
    {:ask, minor}
  end

  defp again(_payment, %{state: "asked", minor: minor}), do: {:ask, minor}

  defp again(payment, %{minor: minor, reference: reference, id: id}) do
    {:ok, amount} = Money.new(minor, payment.currency)
    {:ok, amount} = Money.to_pay(amount)

    MishkaPay.Refund.builder(%{
      provider: payment.provider,
      tenant: payment.tenant,
      payment_id: payment.provider_id,
      amount: amount,
      reference: reference,
      id: id
    })
    |> case do
      {:ok, refund} -> {:done, refund}
      {:error, _never} -> {:error, gettext("Nothing is left to give back.")}
    end
  end

  @doc "Writes what the provider answered to the refund `reference`, and reads the payment again after a yes."
  @spec answered(Payment.t(), String.t(), {:ok, MishkaPay.Refund.t()} | {:error, term()}) :: :ok
  def answered(payment, reference, {:ok, %{id: id}}) do
    now = DateTime.to_iso8601(DateTime.utc_now())
    locked(payment, &write(&1, reference, %{state: "sent", id: id, at: now}))
    _read_now_or_by_the_job = Tending.read(payment)
    :ok
  end

  def answered(payment, reference, {:error, error}) do
    if refused?(error) do
      locked(payment, fn payment ->
        kept = GoingBack.drop(payment, reference)
        Settling.write(payment, :system_going_back, %{going_back: kept})
      end)
    end

    :ok
  end

  defp refused?(%Rejected{code: "idempotency_error"}), do: false
  defp refused?(%Rejected{status: status}), do: status in 400..499 and status != 409

  defp refused?(%module{}),
    do: module in [Declined, Invalid, MissingCredentials, Unsupported]

  defp refused?(_other), do: false

  @doc "Marks what was sent before `payment` was read at its provider as seen: the provider's sum has it."
  @spec seen(Payment.t()) :: {:ok, Payment.t()}
  def seen(%Payment{synced_at: read_at} = payment) do
    now = GoingBack.seen(payment, read_at)

    if GoingBack.refunds(%{going_back: now}) == GoingBack.refunds(payment),
      do: {:ok, payment},
      else: {:ok, Settling.write(payment, :system_going_back, %{going_back: now})}
  end

  @doc "Reads a payment again when a refund of it was sent and its sum may not have it."
  @spec look_again(Payment.t()) :: :done | :later
  def look_again(%Payment{} = payment) do
    with true <- GoingBack.sent?(payment),
         {:error, _not_read} <- Tending.read(payment) do
      :later
    else
      _nothing_or_read -> :done
    end
  end

  defp write(payment, reference, changes) do
    Settling.write(payment, :system_going_back, %{
      going_back: GoingBack.put(payment, reference, changes),
      drive_at: DateTime.utc_now()
    })
  end

  defp locked(%{id: id, site_id: site_id}, fun) do
    {:ok, {:said, answer}} =
      Ash.transaction(Payment, fn ->
        answer = id |> Settling.payment(site_id, :for_update) |> fun.()
        {:said, answer}
      end)

    answer
  end
end
