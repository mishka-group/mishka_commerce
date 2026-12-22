# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Hooks.WebhookAnswered do
  @moduledoc """
  After a message was answered: how long that took goes on its row, and a refused one is counted
  (`MishkaCommerce.Pay.WebhookRejection`). A message in the name of another package's tenant is not ours to
  count. One nobody has keys for names no tenant and is counted for the master.
  """

  use MishkaInstaller.Event.Hook, event: MishkaPay.Events.webhook_answered()

  alias MishkaCommerce.Pay.Helpers.Ours
  alias MishkaCommerce.Pay.{InboxEvent, Tenant, WebhookRejection}

  @impl true
  def call(%{event: %MishkaPay.Event{}} = state),
    do: Ours.run(state, MishkaPay.Events.webhook_answered(), [InboxEvent.MishkaPayAnswerListener])

  def call(%{event: nil, tenant: tenant} = state) do
    case tenant == nil or Tenant.parse(tenant) != :error do
      true -> WebhookRejection.MishkaPayListener.call(state)
      false -> {:reply, state}
    end
  end

  def call(state), do: {:reply, state}
end
