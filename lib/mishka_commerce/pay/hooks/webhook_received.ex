# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Hooks.WebhookReceived do
  @moduledoc """
  Keeps a checked message of a provider in `MishkaCommerce.Pay.InboxEvent`, when it is for a store of
  Commerce. One it could not keep is answered as failed, so the provider sends it again.
  """

  use MishkaInstaller.Event.Hook, event: MishkaPay.Events.webhook_received()

  alias MishkaCommerce.Pay.Helpers.Ours
  alias MishkaCommerce.Pay.InboxEvent

  @impl true
  def call(%{failed: nil} = state),
    do: Ours.run(state, MishkaPay.Events.webhook_received(), [InboxEvent.MishkaPayListener])

  def call(state), do: {:reply, state}
end
