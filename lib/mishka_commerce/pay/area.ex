# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Area do
  @moduledoc """
  The pay area: payments, disputes, payouts and tax, over mishka_pay, which knows the providers.
  """

  @behaviour MishkaCommerce.Area

  alias MishkaCommerce.Pay.Hooks

  @impl true
  def plugins, do: [Hooks.WebhookReceived, Hooks.WebhookAnswered, Hooks.EventProcess]
end
