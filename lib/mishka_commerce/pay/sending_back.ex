# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.SendingBack do
  @moduledoc """
  Sends money back that no order has and a person decided about (`:give_back` of `MishkaCommerce.Pay.Payment`). It is
  the work of the job `:drive` alone (`MishkaCommerce.Pay.Driving`): the person who presses waits for no provider.

  It stays one refund, whoever runs it and how often:

    * The payment is read at its provider before anything is sent. One that is back already needs nothing.
    * Its reference is the id of the payment, for the press, the job and "Try again".
    * It is written on the payment before it is sent (`MishkaCommerce.Pay.Refunding`), and one the provider said yes to is
      never sent again.
    * Money that is only held is let go, which is the same call however often it is made.

  How it went is `give_back_trouble` of the payment, by the names of `MishkaCommerce.Pay.Trouble`. One that passes is
  tried again by the job. Any other waits for a person. A payment that is back leaves "Needs you" by its state.
  """

  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{GoingBack, Payment, Refunding, Settling, Tending, Trouble}

  @over [:refunded, :canceled]

  @type outcome :: {:done, nil} | {:later, Trouble.name()} | {:refused, Trouble.name()}

  @doc "Sends what is left of `payment` back, or says why it is not back yet."
  @spec run(Payment.t()) :: outcome()
  def run(%Payment{status: status}) when status in @over, do: {:done, nil}

  def run(%Payment{give_back_trouble: trouble} = payment) do
    if trouble == nil or Trouble.passes?(trouble),
      do: read(payment, &send_back/1),
      else: {:refused, trouble}
  end

  defp read(payment, next) do
    case Tending.read(payment) do
      {:ok, %{status: status}} when status in @over -> {:done, nil}
      {:ok, now} -> next.(now)
      {:error, error} -> trouble(error)
    end
  end

  defp send_back(%{status: :authorized} = payment) do
    answer =
      Pay.span(:refund, payment, fn ->
        MishkaPay.cancel_payment(payment.provider, payment.provider_id, payment.tenant)
      end)

    read(payment, fn _still_held -> said(answer) end)
  end

  defp send_back(%{id: id, status: status} = payment)
       when status in [:paid, :partially_refunded] do
    case GoingBack.find(payment, id) do
      %{state: state} when state != "asked" ->
        {:later, :not_in_sum}

      _not_sent ->
        answer = Refunding.give(payment, :all, reference: id, by: payment.given_back_by_id)
        over(Settling.payment(id, payment.site_id), answer)
    end
  end

  defp send_back(_no_money_on_it), do: {:done, nil}

  defp over(%{status: status}, _answer) when status in @over, do: {:done, nil}
  defp over(_payment, answer), do: said(answer)

  defp said({:ok, _yes}), do: {:later, :not_in_sum}
  defp said({:error, "" <> _another_refund_has_the_rest}), do: {:later, :not_in_sum}
  defp said({:error, error}), do: trouble(error)

  defp trouble(error) do
    name = Trouble.of(error)
    if Trouble.passes?(name), do: {:later, name}, else: {:refused, name}
  end
end
