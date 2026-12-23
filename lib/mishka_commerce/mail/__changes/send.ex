# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Changes.Send do
  @moduledoc """
  Sends one letter (`MishkaCommerce.Mail.Letter`), once.

  What it says is written before the transaction (`MishkaCommerce.Mail.Sending.ready/1`). Then the row goes from `waiting` to `handed`,
  and in the same transaction the core's mailer writes its own row and its job. Who comes second finds no waiting row. So an email is
  handed over once, or not at all and tried again, and the mailer's job has the letter's id for a provider that knows such a key.

  A channel of a plugin has no such job: it is sent before the transaction, with the id of the letter as the key a gateway tells a second
  try by.

  The row is read again at the end: where an email is sent at once, as in a test, what became of it was told before the letter knew
  its id.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCmsCore.Mail, as: Mailer
  alias MishkaCmsCore.Mail.Delivery
  alias MishkaCommerce.Failure
  alias MishkaCommerce.Mail.{Heard, Sending}
  alias MishkaCommerce.Orders.Order

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_transaction(&prepared/1)
    |> Changeset.after_action(&handed/2)
  end

  defp prepared(%{data: %{channel: "email"} = letter} = changeset) do
    case Sending.ready(letter) do
      {:ok, ready} -> hand(changeset, ready)
      other -> outcome(changeset, other)
    end
  end

  defp prepared(%{data: letter} = changeset) do
    with {:ok, ready} <- Sending.ready(letter),
         {:sent, id} <- Sending.by_plugin(ready, letter) do
      set(changeset, %{
        state: :sent,
        reason: nil,
        subject: ready.subject,
        message_id: id,
        sent_at: DateTime.utc_now()
      })
    else
      other -> outcome(changeset, other)
    end
  end

  defp hand(changeset, ready) do
    changeset
    |> set(%{state: :handed, reason: nil, subject: ready.subject, to: ready.to})
    |> Changeset.put_context(:letter_ready, ready)
  end

  defp outcome(changeset, {:skip, reason}), do: set(changeset, %{state: :skipped, reason: reason})

  defp outcome(changeset, {:skip, reason, detail}),
    do: set(changeset, %{state: :skipped, reason: reason, detail: String.slice(detail, 0, 300)})

  defp outcome(changeset, {:refused, sentence}),
    do:
      set(changeset, %{
        state: :failed,
        reason: :provider,
        detail: String.slice(sentence, 0, 300)
      })

  defp outcome(changeset, {:error, why}),
    do:
      Changeset.add_error(changeset,
        message: "the letter could not be written: #{Failure.shape(why)}"
      )

  defp set(changeset, fields),
    do: Changeset.force_change_attributes(changeset, Map.put(fields, :link, nil))

  defp handed(%{context: %{letter_ready: ready}}, %{site_id: site_id} = letter) do
    ready
    |> Sending.email(letter)
    |> Mailer.deliver(
      site_id: site_id,
      purpose: "commerce:" <> letter.email,
      idempotency_key: letter.id,
      about: letter.order_id && {Order, letter.order_id}
    )
    |> told(letter)
  end

  defp handed(_changeset, letter), do: {:ok, letter}

  defp told({:ok, :suppressed}, letter),
    do: Heard.write(letter, %{state: :skipped, reason: :plugin})

  defp told({:ok, %{id: id, site_id: site_id}}, letter) do
    delivery = Ash.get!(Delivery, id, tenant: site_id, authorize?: false)
    Heard.write(letter, Map.put(Heard.of(delivery), :delivery_id, id))
  end

  defp told({:error, :not_configured}, letter),
    do: Heard.write(letter, %{state: :failed, reason: :not_configured})

  defp told({:error, _reason}, _letter), do: {:error, "the mailer did not take the letter"}
end
