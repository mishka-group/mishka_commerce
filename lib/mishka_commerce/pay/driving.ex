# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Driving do
  @moduledoc """
  Brings money to its order, however often it takes. A payment whose money came and whose order is not there, or does
  not know, is given to whoever places orders (`MishkaCommerce.Pay.Placing`).

  Four callers do the same thing, and one of them is enough: the job of `MishkaCommerce.Pay.Payment`, which finds the
  row by its `drive_at`; what hears that a payment changed, which only starts that job; the page a buyer comes back
  to (`MishkaCommerce.Pay.place_order/1`); and a person who accepts a payment. A try that did not end it is made
  again, after a minute at first and at most six hours apart.

  ## Telemetry

  `[:mishka_cms, :commerce_pay, :drive]`, `%{count: 1, tries: n}`, `%{site_id:, provider:, payment_id:, outcome:}`: the
  outcome `:done`, `:later` or `:refused`.
  """

  alias MishkaCommerce.{Areas, Failure}
  alias MishkaCommerce.Pay.{Checkout, Figures, Moves, Payment, Refunding, Settling}

  @event [:mishka_cms, :commerce_pay, :drive]
  @longest 360

  @type outcome :: :done | :later | :not_owed | {:refused, String.t()}

  @doc "Does what `payment` still needs. `placing` are the modules that write orders."
  @spec drive(Payment.t(), [module()]) :: outcome()
  def drive(%Payment{} = payment, placing \\ Areas.placing()) do
    Moves.outside!("drive")
    :ok = Settling.arrived(payment)

    case Settling.payment(payment.id, payment.site_id) do
      nil -> :done
      now -> now |> driven(placing) |> said(now)
    end
  end

  @doc "Has the order of an attempt written or settled, with its payment or with none when it costs nothing."
  @spec place(Checkout.t(), Payment.t() | nil, [module()]) :: outcome()
  def place(checkout, payment, placing \\ Areas.placing()) do
    Enum.reduce_while(placing, :later, fn module, _none_yet ->
      case asked(module, checkout, payment) do
        {:refuse, sentence} -> {:halt, {:refused, sentence}}
        {:error, :paid_twice} -> {:halt, :not_owed}
        {:error, _reason} -> {:cont, :later}
        {_state, %Checkout{}} -> {:halt, :done}
      end
    end)
  end

  defp asked(module, checkout, payment) do
    module.place(checkout, payment)
  catch
    kind, reason ->
      Failure.log("#{inspect(module)} placing an order", kind, reason, __STACKTRACE__)
      {:error, :failed}
  end

  # What was sent back and not seen in the provider's sum is read again first.
  defp driven(payment, placing) do
    sent = Refunding.look_again(payment)

    case todo(payment) do
      nil -> sent
      checkout -> checkout |> place(payment, placing) |> after_all(payment, sent)
    end
  end

  # A refusal of the gate can end it too: the payment then has its reason, and waits for a person.
  defp after_all(outcome, %{id: id, site_id: site_id} = payment, sent) do
    if outcome == :not_owed, do: Settling.not_owed(payment)

    case {outcome, id |> Settling.payment(site_id) |> todo()} do
      {{:refused, _sentence} = refused, _checkout} -> refused
      {_placed, nil} -> sent
      {_placed, _checkout} -> :later
    end
  end

  @doc "The attempt whose order has to be written or told about `payment`, or nil when nothing has to be."
  @spec todo(Payment.t() | nil) :: Checkout.t() | nil
  def todo(nil), do: nil
  def todo(%{given_back_at: %DateTime{}}), do: nil

  def todo(%{order_id: "" <> _} = payment) do
    with %{state: state} = checkout when state in [:waiting, :held, :closed] <- attempt(payment),
         true <- Figures.taken(payment) > 0 do
      waits_for(checkout, payment)
    else
      _nothing_more -> nil
    end
  end

  def todo(%{needs: needs} = payment) do
    with true <- needs == :no_order or payment.accepted_at != nil,
         %Checkout{} = checkout <- attempt(payment),
         true <- comes?(checkout, payment.status) do
      checkout
    else
      _nothing -> nil
    end
  end

  defp comes?(_checkout, status) when status in [:paid, :authorized], do: true
  defp comes?(%{by_hand: by_hand}, status), do: by_hand and status == :pending

  # A part a person took by hand is not the end of what is waited for.
  defp waits_for(%{by_hand: true}, %{status: :pending}), do: nil
  defp waits_for(checkout, _payment), do: checkout

  defp attempt(%{reference: reference, site_id: site_id}) do
    case Ecto.UUID.cast(reference || "") do
      {:ok, id} -> Settling.checkout(id, site_id)
      :error -> nil
    end
  end

  # A write of the provider's word that came meanwhile set another time, and keeps it.
  defp said(outcome, payment) do
    tries = payment.drive_tries + 1

    attrs =
      case outcome do
        :done ->
          %{drive_at: nil, drive_tries: 0}

        _again ->
          %{drive_at: DateTime.add(DateTime.utc_now(), wait(tries), :minute), drive_tries: tries}
      end

    :ok = Settling.driven(payment, attrs)

    :telemetry.execute(@event, %{count: 1, tries: tries}, %{
      site_id: payment.site_id,
      provider: payment.provider,
      payment_id: payment.id,
      outcome: word(outcome)
    })

    outcome
  end

  defp word({:refused, _sentence}), do: :refused
  defp word(outcome), do: outcome

  defp wait(tries) when tries < 9, do: Integer.pow(2, tries - 1)
  defp wait(_many), do: @longest
end
