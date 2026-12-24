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

  What was sent back and is not in the provider's sum yet is read again first. When the gate refuses the money for
  good, the payment has its reason and waits for a person. A part that a person took by hand is not the end of what
  is waited for, and a time the provider's word set meanwhile is kept.

  Every change of a payment that has an order is told to who writes orders too, so the order counts its money again
  (`c:MishkaCommerce.Pay.Placing.money_moved/2`).

  Money a person gives back is brought to its buyer in the same way (`MishkaCommerce.Pay.SendingBack`): tried again while
  what is wrong may pass by itself, and otherwise left with the reason on it until a person presses "Try again".

  ## Telemetry

  `[:mishka_cms, :commerce_pay, :drive]`, `%{count: 1, tries: n}`, `%{site_id:, provider:, payment_id:, outcome:}`: the
  outcome `:done`, `:later` or `:refused`.
  """

  alias MishkaCommerce.{Areas, Failure}

  alias MishkaCommerce.Pay.{
    Checkout,
    Figures,
    Moves,
    Payment,
    Refunding,
    SendingBack,
    Settling,
    Trouble
  }

  @event [:mishka_cms, :commerce_pay, :drive]
  @longest 360

  @type outcome :: :done | :later | :not_owed | :order_ended | {:refused, String.t()}

  @doc "Does what `payment` still needs. `placing` are the modules that write orders."
  @spec drive(Payment.t(), [module()]) :: outcome()
  def drive(%Payment{} = payment, placing \\ Areas.placing()) do
    Moves.outside!("drive")
    :ok = payment |> now() |> arrived()

    case now(payment) do
      nil -> :done
      %{given_back_at: %DateTime{}} = now -> now |> SendingBack.run() |> sent_back(now)
      now -> now |> driven(placing) |> counted(now, placing) |> said(now)
    end
  end

  defp counted(outcome, %{id: id, site_id: site_id}, placing) do
    case Settling.payment(id, site_id) do
      %{order_id: "" <> _ = order_id} ->
        if Enum.all?(placing, &heard?(&1, order_id, site_id)), do: outcome, else: :later

      _no_order ->
        outcome
    end
  end

  defp heard?(module, order_id, site_id) do
    if Code.ensure_loaded?(module) and function_exported?(module, :money_moved, 2),
      do:
        match?({:ok, {:ok, _counted}}, Failure.guarded(module, :money_moved, [order_id, site_id])),
      else: true
  end

  defp now(%{id: id, site_id: site_id}), do: Settling.payment(id, site_id)

  defp arrived(%{given_back_at: nil} = payment), do: Settling.arrived(payment)
  defp arrived(_decided_or_gone), do: :ok

  defp sent_back({outcome, trouble}, payment) do
    Settling.locked(payment, fn now ->
      if now.status in [:refunded, :canceled],
        do: wrote(now, :done, nil),
        else: wrote(now, outcome, trouble)
    end)

    told(outcome, payment)
    if outcome == :refused, do: {:refused, Trouble.sentence(trouble)}, else: outcome
  end

  defp wrote(payment, outcome, trouble) do
    attrs = outcome |> next(payment) |> Map.put(:give_back_trouble, trouble)
    Settling.write(payment, :system_sent_back, attrs)
  end

  @doc "Has the order of an attempt written or settled, with its payment or with none when it costs nothing."
  @spec place(Checkout.t(), Payment.t() | nil, [module()]) :: outcome()
  def place(checkout, payment, placing \\ Areas.placing()) do
    Enum.reduce_while(placing, :later, fn module, _none_yet ->
      case asked(module, checkout, payment) do
        {:refuse, sentence} -> {:halt, {:refused, sentence}}
        {:error, :paid_twice} -> {:halt, :not_owed}
        {:error, :order_ended} -> {:halt, :order_ended}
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

  defp driven(payment, placing) do
    sent = Refunding.look_again(payment)

    case todo(payment) do
      nil -> sent
      checkout -> checkout |> place(payment, placing) |> after_all(payment, sent)
    end
  end

  defp after_all(outcome, %{id: id, site_id: site_id} = payment, sent) do
    if outcome == :not_owed, do: Settling.not_owed(payment)
    if outcome == :order_ended, do: Settling.came_late(payment)

    left = id |> Settling.payment(site_id) |> todo()

    case {outcome, left} do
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
         true <- payment |> Figures.taken() |> Money.positive?() do
      waits_for(checkout, payment)
    else
      _nothing_more -> nil
    end
  end

  def todo(%{needs: needs} = payment) do
    with true <- needs == :no_order or payment.accepted_at != nil,
         %Checkout{} = checkout <- attempt(payment),
         true <- Settling.counts?(checkout, payment) do
      checkout
    else
      _nothing -> nil
    end
  end

  defp waits_for(%{by_hand: true}, %{status: :pending}), do: nil
  defp waits_for(checkout, _payment), do: checkout

  defp attempt(%{reference: reference, site_id: site_id}) do
    case Ecto.UUID.cast(reference || "") do
      {:ok, id} -> Settling.checkout(id, site_id)
      :error -> nil
    end
  end

  defp said(outcome, payment) do
    :ok = Settling.driven(payment, next(outcome, payment))
    told(outcome, payment)
    outcome
  end

  defp next(:done, _payment), do: %{drive_at: nil, drive_tries: 0}
  defp next(:refused, _payment), do: %{drive_at: nil, drive_tries: 0}

  defp next(_again, %{drive_tries: before}) do
    tries = before + 1
    %{drive_at: next_at(tries), drive_tries: tries}
  end

  @doc "When to try once more after `tries` that did not end it: a minute at first, at most six hours."
  @spec next_at(pos_integer()) :: DateTime.t()
  def next_at(tries), do: DateTime.add(DateTime.utc_now(), wait(tries), :minute)

  defp told(outcome, payment) do
    :telemetry.execute(@event, %{count: 1, tries: payment.drive_tries + 1}, %{
      site_id: payment.site_id,
      provider: payment.provider,
      payment_id: payment.id,
      outcome: word(outcome)
    })
  end

  defp word({:refused, _sentence}), do: :refused
  defp word(outcome), do: outcome

  defp wait(tries) when tries < 9, do: Integer.pow(2, tries - 1)
  defp wait(_many), do: @longest
end
