# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Hooks.PaymentChanged do
  @moduledoc """
  Says what a payment that was just written is for (`MishkaCommerce.Pay.Settling.arrived/1`), before anybody
  else hears of it, and starts the job that brings it to its order. No order is placed here: mishka_pay stops who takes
  longer than some seconds and tells nobody. Without this the job finds the payment by itself, a minute later.
  """

  use MishkaInstaller.Event.Hook,
    event: MishkaPay.Events.payment_changed(),
    initial: %{priority: 1}

  alias MishkaCommerce.Pay.{Payment, Settling}

  @impl true
  def call(%{record: %Payment{} = payment} = state) do
    :ok = Settling.arrived(payment)
    AshOban.run_trigger(payment, :drive)
    {:reply, state}
  end

  def call(state), do: {:reply, state}
end
