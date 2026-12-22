# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.LifeTest do
  # The life of an attempt to pay, as the table in docs/handoffs/2026-12-22-getting-paid.md has it: the provider here
  # is a map of pages and payments, and whatever a random run does to them, the rules at the end of each step hold.
  use MishkaCommerce.Test.Case, async: true
  use ExUnitProperties

  import MishkaCommerce.Test.Pay, only: [connected: 1, connection: 1, payments: 1]
  import MishkaCommerce.Test.Provider, only: [now: 1, put: 4, set: 2]

  alias MishkaCommerce.{Money, Pay}
  alias MishkaCommerce.Pay.{Checkout, Moves}
  alias MishkaCommerce.Test.Provider

  # --- the shop -----------------------------------------------------------------------------------

  @versions %{"v1" => 5000, "v2" => 9000, "v3" => 3000}

  defp usd(minor), do: Money.new(minor, "USD") |> elem(1)

  defp shop do
    world() |> store(:kiln) |> connected() |> switch("provider_tax", false)
  end

  defp press(world, cart, version, attempt) do
    Pay.checkout(site_id(world), %{
      way: "stripe:card",
      cart_id: cart,
      cart_version: version,
      attempt: attempt,
      total: usd(@versions[version]),
      tax: nil,
      success_url: "https://shop.test/a",
      cancel_url: "https://shop.test/b"
    })
  end

  defp told(run, payment), do: Provider.tell(run.world, run.agent, payment)

  defp attempts(world),
    do: Checkout |> Ash.read!(tenant: site_id(world), authorize?: false) |> Enum.sort_by(& &1.id)

  defp attempt(world, id),
    do: Ash.get(Checkout, id, tenant: site_id(world), authorize?: false, not_found_error?: false)

  # What lane 5.1 does when a payment is told: the order of the version that was asked for, once for a cart, in one
  # transaction with the settling. `:crash` breaks it after the settling, before the commit. `:another` is a shop that
  # forgets the order the cart has and writes one more.
  defp place(world, payment, orders, how \\ :once) do
    with {:ok, %Checkout{cart_id: cart} = checkout} <- attempt(world, payment.reference),
         had = Agent.get(orders, &Map.get(&1, cart)),
         id = if(how == :another, do: nil, else: had) || Ecto.UUID.generate(),
         {:ok, id} <-
           Ash.transaction(Checkout, fn -> write(checkout, payment, id, how == :crash) end) do
      assert had in [nil, id], "the cart has two orders"
      Agent.update(orders, &Map.put(&1, cart, id))
    end
  end

  defp write(checkout, payment, id, crash) do
    order = %{
      id: id,
      cart_id: checkout.cart_id,
      cart_version: checkout.cart_version,
      total: Checkout.total(checkout)
    }

    case Pay.settle(checkout, payment, order) do
      {state, _checkout} when state != :error and not crash -> id
      _refused_or_crash -> Ash.DataLayer.rollback(Checkout, :no_order)
    end
  end

  # --- the rules ----------------------------------------------------------------------------------

  defp rules!(world, orders, before) do
    attempts = attempts(world)
    payments = payments(world)
    orders = Agent.get(orders, & &1)

    for {cart, order} <- orders, do: order_has_its_money!(cart, order, attempts, payments)
    for payment <- payments, do: money_is_known!(payment, Map.values(orders))

    # Never two orders for one payment, nor two payments for one order.
    taken = for %{order_id: "" <> id} <- payments, do: id
    assert taken == Enum.uniq(taken)

    # Never two orders for one cart, whichever attempt each was paid on.
    ordered = for %{order_id: "" <> _} = attempt <- attempts, do: attempt.cart_id
    assert ordered == Enum.uniq(ordered)

    # One attempt of a cart can be paid at a time.
    payable = attempts |> Enum.filter(&Moves.payable?/1) |> Enum.map(& &1.cart_id)
    assert payable == Enum.uniq(payable)

    for %{id: id, state: now} = attempt <- attempts, was = before[id], was != now do
      never_back!(attempt, was, payments)
    end

    Map.new(attempts, &{&1.id, &1.state})
  end

  # No order without its money, but for one whose money was let go, which is closed.
  defp order_has_its_money!(cart, order, attempts, payments) do
    assert [%{cart_id: ^cart} = of] = Enum.filter(attempts, &(&1.order_id == order))
    paid = Enum.find(payments, &(&1.id == of.payment_id))

    assert %{order_id: ^order, given_back_at: nil} = paid
    assert {paid.reference, paid.key_set} == {of.id, of.key_set}
    assert Pay.amount(paid) == Checkout.total(of)
    gone? = paid.status in [:canceled, :failed]

    case of.state do
      :closed -> assert paid.needs == :money_gone
      waits when waits in [:held, :waiting] -> refute gone?
      state -> assert state == :settled
    end
  end

  # No money without an order or a notice, and an order the shop does not have is no order.
  defp money_is_known!(%{order_id: nil, needs: needs}, _orders),
    do: assert(is_atom(needs) and needs)

  defp money_is_known!(%{order_id: id}, orders), do: assert(id in orders)

  # Never a step back, and one that was over comes back only by a person's word.
  defp never_back!(attempt, was, payments) do
    assert attempt.state in reachable(was), "#{was} became #{attempt.state}"

    if was in [:superseded, :closed],
      do: assert(Enum.find(payments, &(&1.id == attempt.payment_id)).accepted_at)
  end

  defp reachable(state, seen \\ []) do
    next = Moves.paths()[state] -- seen
    Enum.uniq(next ++ Enum.flat_map(next, &reachable(&1, [state | next ++ seen])))
  end

  # --- one step of a run ---------------------------------------------------------------------------

  # The number of a row counts from the newest, so an event nearly always finds one.
  defp nth, do: frequency([{4, constant(0)}, {2, constant(1)}, {1, integer(0..9)}])

  defp events do
    frequency([
      {6, tuple({constant(:press), member_of([:same, :next]), nested()})},
      {2, tuple({constant(:change), member_of(Map.keys(@versions))})},
      {8, tuple({constant(:pay), nth()})},
      {7, tuple({constant(:tell), nth(), boolean()})},
      {2, constant({:two_tabs})},
      {5, tuple({constant(:place), nth(), member_of([:once, :once, :once, :crash, :another])})},
      {2, tuple({constant(:return), nth()})},
      {1, tuple({constant(:line), member_of([false, false, true, :lost])})},
      {1, tuple({constant(:expire), nth()})},
      {3, tuple({constant(:accept), nth(), member_of([:once, :another])})},
      {1, tuple({constant(:give_back), nth()})},
      {1, tuple({constant(:mode), member_of([:test, :live])})},
      {2, tuple({constant(:hold), boolean()})},
      {4, tuple({constant(:later), member_of(["succeeded", "canceled"]), nth()})},
      {1, tuple({constant(:closes), boolean()})},
      {1, constant({:job})}
    ])
  end

  # What may happen while the provider answers.
  defp nested do
    frequency([
      {5, constant(nil)},
      {1, tuple({constant(:change), member_of(Map.keys(@versions))})},
      {1, constant({:pay_now})},
      {1, constant({:press_again})}
    ])
  end

  defp step({:press, which, nested}, run) do
    run = if which == :next, do: %{run | attempt: run.attempt + 1}, else: run
    set(run.agent, during: nested && fn page -> during(nested, page, run) end)
    _answer = press(run.world, run.cart, run.version, run.attempt)
    set(run.agent, during: nil)
    # A change that came while it was opened is the shop's version now.
    %{run | version: Agent.get(run.shop, & &1) || run.version}
  end

  defp step({:change, version}, run) do
    Agent.update(run.shop, fn _was -> version end)
    :ok = Pay.cart_changed(site_id(run.world), run.cart, version)

    # Nothing of the old cart can be paid any more, but for what was paid already.
    for old <- attempts(run.world), Moves.payable?(old), old.cart_version != version do
      assert Enum.any?(payments(run.world), &(&1.reference == old.id))
    end

    attempt = if version == run.version, do: run.attempt, else: run.attempt + 1
    %{run | version: version, attempt: attempt}
  end

  defp step({:pay, nth}, run), do: with_nth(run, :pages, nth, &Provider.pay(run.agent, &1))

  # The buyer pays, and before the shop hears of it pays the next attempt in another tab.
  defp step({:two_tabs}, run) do
    Enum.reduce(
      [{:pay, 0}, {:press, :next, nil}, {:pay, 0}, {:tell, 0, false}, {:tell, 1, false}],
      run,
      &step/2
    )
  end

  defp step({:tell, nth, twice?}, run) do
    times = if twice?, do: 2, else: 1

    with_nth(run, :payments, nth, fn payment ->
      for _time <- 1..times, now(run.agent).down == false, do: told(run, payment)
    end)
  end

  defp step({:place, nth, how}, run) do
    with_payment(run, nth, &place(run.world, &1, run.orders, how))
  end

  defp step({:return, nth}, run) do
    case newest(attempts(run.world), nth) do
      nil -> run
      checkout -> run |> tap(fn _run -> Pay.refresh(checkout) end)
    end
  end

  defp step({:line, down}, run) do
    set(run.agent, down: down)
    %{run | lost?: run.lost? or down == :lost}
  end

  defp step({:closes, can?}, run),
    do:
      run
      |> Map.update!(:closed?, &(&1 and can?))
      |> tap(fn _run -> set(run.agent, closes: can?) end)

  defp step({:expire, nth}, run) do
    with_nth(run, :pages, nth, fn page ->
      if now(run.agent).pages[page].status == "open",
        do: put(run.agent, :pages, page, %{status: "expired"})
    end)
  end

  defp step({:give_back, nth}, run),
    do: with_payment(run, nth, &Pay.give_back(&1, authorize?: false))

  # An accepted payment is told to whoever places orders, who does.
  defp step({:accept, nth, how}, run) do
    with_payment(run, nth, fn payment ->
      with {:ok, accepted} <- Pay.accept(payment, authorize?: false),
           do: place(run.world, accepted, run.orders, how)
    end)
  end

  defp step({:mode, mode}, run) do
    MishkaCommerce.set_provider_mode!(connection(run.world), mode,
      tenant: site_id(run.world),
      authorize?: false
    )

    run
  end

  defp step({:hold, on}, run),
    do: %{run | world: setting(run.world, "commerce.pay.capture_when_sent", on)}

  # The held money is taken, or let go.
  defp step({:later, status, nth}, run) do
    with_nth(run, :payments, nth, fn payment ->
      if now(run.agent).payments[payment]["status"] == "requires_capture",
        do: put(run.agent, :payments, payment, %{"status" => status})
    end)
  end

  defp step({:job}, run) do
    for checkout <- attempts(run.world),
        do: Ash.update!(checkout, %{}, action: :tend, authorize?: false)

    run
  end

  defp during({:change, version}, _page, run) do
    Agent.update(run.shop, fn _was -> version end)
    Pay.cart_changed(site_id(run.world), run.cart, version)
  end

  # The buyer pays, the shop hears it and the order is there, before we read the provider's first answer.
  defp during({:pay_now}, page, run) do
    payment = Provider.pay(run.agent, page)

    if now(run.agent).down == false do
      told(run, payment)
      run.world |> payments() |> Enum.each(&place(run.world, &1, run.orders))
    end
  end

  defp during({:press_again}, _page, run),
    do: press(run.world, run.cart, run.version, run.attempt + 1)

  defp with_nth(run, kind, nth, fun) do
    id = run.agent |> now() |> Map.fetch!(kind) |> Map.keys() |> newest(nth)
    if id, do: fun.(id)
    run
  end

  defp with_payment(run, nth, fun) do
    payment = run.world |> payments() |> newest(nth)
    if payment, do: fun.(payment)
    run
  end

  defp newest([], _nth), do: nil

  defp newest(rows, nth) do
    rows
    |> Enum.sort_by(fn row -> if is_binary(row), do: row, else: row.id end, :desc)
    |> Enum.at(rem(nth, length(rows)))
  end

  property "whatever happens, in whatever order: money, orders and notices agree, and nothing goes back" do
    check all events <- list_of(events(), min_length: 10, max_length: 40),
              max_runs: String.to_integer(System.get_env("LIFE_RUNS") || "25") do
      run = %{
        world: shop(),
        cart: Ecto.UUID.generate(),
        version: "v1",
        attempt: 1,
        closed?: true,
        lost?: false,
        agent: Provider.start(),
        orders: start_link_agent(%{}),
        shop: start_link_agent(nil)
      }

      events |> Enum.reduce({run, %{}}, &played/2) |> settled_down!()
    end
  end

  defp start_link_agent(value), do: Agent.start_link(fn -> value end) |> elem(1)

  # The line is back, every message came and the job ran: nothing is lost, and nothing that ended can be paid.
  defp settled_down!({run, before}) do
    set(run.agent, down: false, closes: true, during: nil)
    for {payment, _said} <- now(run.agent).payments, do: told(run, payment)
    step({:job}, run)
    rules!(run.world, run.orders, before)

    known = run.world |> payments() |> Enum.map(& &1.provider_id) |> Enum.sort()
    assert known == run.agent |> now() |> Map.fetch!(:payments) |> Map.keys() |> Enum.sort()

    # A page that can be paid is of an attempt that can be. One whose address never reached us, or that the provider
    # could not end, is the exception, and its payment is a notice.
    if run.closed? and not run.lost? do
      mine = for attempt <- attempts(run.world), Moves.payable?(attempt), do: attempt.checkout_id
      open = for {id, %{status: "open"}} <- now(run.agent).pages, do: id
      assert open -- mine == []
    end

    for %{state: state} = attempt <- attempts(run.world), state not in [:opening, :open] do
      assert attempt.to_close == []
      # A provider that could not end one is watched instead.
      if run.closed?, do: assert(now(run.agent).pages[attempt.checkout_id][:status] != "open")
    end
  end

  defp played(event, {run, before}) do
    run = step(event, run)
    {run, rules!(run.world, run.orders, before)}
  end
end
