# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.ProviderTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Shop

  alias MishkaCommerce.Test.Provider

  setup do
    world = shop()
    provider = Provider.start()
    payment = paid(world, provider, opened(world))
    %{provider: provider, payment: payment}
  end

  defp at_the_same_point(provider, payment, minor) do
    :ok = :sys.suspend(provider)

    asks =
      for n <- 1..2 do
        Task.async(fn ->
          MishkaPay.refund(%{
            provider: payment.provider,
            tenant: payment.tenant,
            payment_id: payment.provider_id,
            amount: usd(minor),
            reference: "refund-#{n}"
          })
        end)
      end

    step(provider, asks)
    Task.await_many(asks)
  end

  defp step(provider, asks) do
    all_wait(provider, asks)
    :ok = :sys.resume(provider)

    if Enum.any?(asks, &Process.alive?(&1.pid)) do
      :ok = :sys.suspend(provider)
      step(provider, asks)
    end
  end

  defp all_wait(provider, asks) do
    {:message_queue_len, waiting} = Process.info(provider, :message_queue_len)

    if waiting < Enum.count(asks, &Process.alive?(&1.pid)) do
      :erlang.yield()
      all_wait(provider, asks)
    end
  end

  test "it counts two refunds asked at the same point", %{provider: provider, payment: payment} do
    assert [{:ok, _one}, {:ok, _two}] = at_the_same_point(provider, payment, 2000)
    assert %{over: 0, payments: payments, refunds: [_, _]} = Provider.now(provider)
    assert %{refunded: 4000} = payments[payment.provider_id]
  end

  test "it gives back no more than it took to two at the same point", now do
    answers = at_the_same_point(now.provider, now.payment, 3000)
    assert [_refused] = for({:error, _reason} = refused <- answers, do: refused)
    assert %{over: 1, payments: payments, refunds: [_one]} = Provider.now(now.provider)
    assert %{refunded: 3000} = payments[now.payment.provider_id]
  end
end
