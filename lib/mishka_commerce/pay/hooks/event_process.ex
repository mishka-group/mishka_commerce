# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Hooks.EventProcess do
  @moduledoc """
  Works one message of the inbox: reads the payment or the dispute it is about from the provider again and
  writes it, then announces a refund or a payout. In this order, so the payment's row already counts the
  refund.
  """

  use MishkaInstaller.Event.Hook, event: MishkaPay.Events.event_process()

  alias MishkaCommerce.Pay.{Dispute, InboxEvent, Payment}
  alias MishkaCommerce.Pay.Helpers.Ours

  @listeners [
    Payment.MishkaPayListener,
    Dispute.MishkaPayListener,
    InboxEvent.MishkaPayChangesListener
  ]

  @impl true
  def call(%{failed: nil} = state),
    do: Ours.run(state, MishkaPay.Events.event_process(), @listeners)

  def call(state), do: {:reply, state}
end
