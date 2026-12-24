# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Changes.Remind do
  @moduledoc """
  Sends the next reminder of a left cart. `by: :rule` is the job, which sends what is due and says when to look again; `by: :person` a press, which
  is refused with a sentence when nobody may be written to.

  Whether it may go is asked before the transaction (`MishkaCommerce.Carts.Reminding`). The reminder and its letter are written in it, and the
  reminder is one row for its number, so of two that come at once one is refused by the database and nothing goes twice.
  """

  use Ash.Resource.Change

  import Ash.Expr

  alias Ash.Changeset
  alias MishkaCommerce.Carts.{CartReminder, Recovery, Refusals, Reminding}
  alias MishkaCommerce.Mail
  alias MishkaCommerce.Store.Mailboxes

  @again 6

  @impl true
  def change(changeset, opts, context) do
    changeset
    |> Changeset.before_transaction(&chosen(&1, opts[:by], context))
    |> Changeset.after_action(&sent/2)
  end

  defp chosen(%{data: %{id: id, site_id: site_id}} = changeset, by, context) do
    changeset = Changeset.atomic_update(changeset, :updated_at, expr(updated_at))

    case Reminding.of(id, site_id) do
      nil -> Refusals.add(changeset, :not_left)
      cart -> choose(changeset, by, cart, context)
    end
  end

  defp choose(changeset, :person, cart, %{actor: actor}) do
    nth = Reminding.by_hand(cart.reminders)
    typed = Changeset.get_argument(changeset, :code)
    code = Reminding.works(typed, cart.site_id)

    cond do
      why = Reminding.why_not(cart) -> Refusals.add(changeset, why)
      nth == nil -> Refusals.add(changeset, :enough)
      typed != nil and code == nil -> Refusals.add(changeset, :no_code)
      true -> goes(changeset, cart, %{nth: nth, email: email(nth, code), code: code}, actor)
    end
  end

  defp choose(changeset, :rule, cart, _context) do
    now = DateTime.utc_now()

    case cart.left_at && Recovery.next(Recovery.steps(cart.site_id), cart.left_at, cart.reminders) do
      nil ->
        later(changeset, nil)

      {step, at} ->
        if(DateTime.after?(at, now), do: later(changeset, at), else: due(changeset, cart, step))
    end
  end

  defp due(changeset, cart, step) do
    case Reminding.why_not(cart) do
      nil ->
        if Reminding.for_them?(step, cart),
          do:
            goes(changeset, cart, %{step | code: Reminding.works(step.code, cart.site_id)}, nil),
          else: later(changeset, nil)

      :short ->
        later(changeset, short_until(cart))

      _never ->
        later(changeset, nil)
    end
  end

  defp short_until(%{left_at: left_at}) do
    now = DateTime.utc_now()
    if DateTime.diff(now, left_at, :day) < 7, do: DateTime.add(now, @again, :hour)
  end

  defp email(_nth, code) when code != nil, do: "cart3"
  defp email(nth, nil), do: "cart#{nth}"

  defp later(changeset, at), do: Changeset.force_change_attribute(changeset, :remind_at, at)

  defp goes(changeset, cart, step, person) do
    sent = [%{nth: step.nth, inserted_at: DateTime.utc_now()} | cart.reminders]
    next = Recovery.next(Recovery.steps(cart.site_id), cart.left_at, sent)

    changeset
    |> later(next && elem(next, 1))
    |> Changeset.put_context(:reminder, %{cart: cart, step: step, person: person})
  end

  defp sent(%{context: %{reminder: %{cart: cart, step: step, person: person}}}, saved) do
    customer = Reminding.customer(cart)

    if room?(cart, customer),
      do: with(:ok <- written(cart, step, person, customer), do: {:ok, saved}),
      else: if(person, do: {:error, Refusals.error(:full)}, else: {:ok, saved})
  end

  defp sent(_nothing_due, saved), do: {:ok, saved}

  defp room?(_cart, %{} = _customer), do: true

  defp room?(%{email: email, site_id: site_id}, nil),
    do: email |> Mailboxes.open(site_id) |> Mailboxes.count() == :ok

  defp written(%{site_id: site_id} = cart, step, person, customer) do
    scope = [tenant: site_id, authorize?: false]

    facts = %{
      cart_id: cart.id,
      nth: step.nth,
      email: step.email,
      code: step.code,
      by: if(person, do: :person, else: :rule),
      person_id: person && person.id
    }

    with {:ok, reminder} <- Ash.create(CartReminder, facts, scope),
         {:ok, letter} <- letter(cart, reminder, customer),
         {:ok, _named} <- Ash.update(reminder, %{letter_id: letter && letter.id}, scope),
         do: :ok
  end

  defp letter(cart, %{id: id} = reminder, customer) do
    facts = %{
      once: id,
      cart_id: cart.id,
      customer_id: customer && customer.id,
      to: cart.email,
      name: Reminding.name(cart, customer),
      language: cart.language,
      by_hand: reminder.by == :person,
      words: if(reminder.code, do: %{"code" => reminder.code}, else: %{})
    }

    case Mail.post(cart.site_id, reminder.email, facts) do
      {:ok, :off} -> {:error, Refusals.error(:off)}
      answer -> answer
    end
  end
end
