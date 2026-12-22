# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Helpers.Ours do
  @moduledoc """
  Which events of mishka_pay are for Commerce. Its events reach every listener of the node, and another
  package may take payments through it on the same site, so each hook of `MishkaCommerce.Pay.Hooks` asks here
  first (ADR 0005).

  ## Telemetry

    * `[:mishka_cms, :commerce_pay, :foreign_event]`, measurement `%{count: 1}`: an event of a tenant that is
      not a store of Commerce, left alone. Its metadata is the mishka_pay event (`:event`), the `:provider`
      and the `:type`. The tenant is not in it: it is not ours to tell.
  """

  alias MishkaCommerce.Pay.Tenant

  @foreign [:mishka_cms, :commerce_pay, :foreign_event]

  @doc "Runs `listeners` over `state` one after the other when `tenant` is a store of Commerce."
  @spec run(map(), String.t(), [module()]) :: {:reply, map()}
  def run(%{event: %MishkaPay.Event{} = event} = state, name, listeners) do
    case Tenant.parse(event.tenant) do
      {:ok, _store} ->
        {:reply, Enum.reduce(listeners, state, &heard/2)}

      :error ->
        meta = %{event: name, provider: event.provider, type: event.type}
        :telemetry.execute(@foreign, %{count: 1}, meta)
        {:reply, state}
    end
  end

  # A listener that is newer than the mishka_pay in use is not there.
  defp heard(listener, state) do
    case Code.ensure_loaded?(listener) do
      true ->
        {:reply, state} = listener.call(state)
        state

      false ->
        state
    end
  end
end
