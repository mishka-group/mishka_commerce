# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.LifeTest do
  # The life of money, as the tables in docs/handoffs/2026-12-22-getting-paid.md have it. Two buyers fill, press, pay
  # and return in two shops on one account of a provider that remembers. Whatever a random run does, in whatever order,
  # the rules at the end of each step hold, and they are asked of the provider's books, the shop's orders and the page
  # "Needs you", not of the code under test.
  use MishkaCommerce.Test.Case, async: true
  use ExUnitProperties

  import MishkaCommerce.Test.Pay,
    only: [bought: 3, connected: 3, connection: 1, payments: 1, worked: 1]

  import MishkaCommerce.Test.Provider, only: [now: 1, put: 4, set: 2]
  import MishkaCommerce.Test.Shop

  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Checkout, Moves, Payment}
  alias MishkaCommerce.Test.{Orders, Provider}

  @by_hand :mark_paid in Enum.map(Ash.Resource.Info.actions(Payment), & &1.name)
  @prices %{"v1" => 5000, "v2" => 9000, "v3" => 3000}
  @carts [:mara, :tom]
  @ways if @by_hand,
          do: ["stripe:card", "stripe:card", "offline:bank_transfer"],
          else: ["stripe:card"]

  # --- the rules ----------------------------------------------------------------------------------

  defp rules!(run, before) do
    attempts = attempts(run.world)
    payments = payments(run.world)
    orders = Orders.all(run.orders)
    ids = for {_cart, %{id: id}} <- orders, do: id

    for {cart, order} <- orders, do: order!(run, cart, order, attempts, payments)

    assert [] =
             for(%{needs: nil} = payment <- payments, payment.order_id not in ids, do: payment.id),
           "money that nobody knows of"

    assert [] = for(%{order_id: "" <> id} <- payments, id not in ids, do: id),
           "the money of an order that is not there"

    one_each!(run, attempts)
    for attempt <- attempts, was = before[attempt.id], do: never_back!(attempt, was, payments)

    # Nobody ever asked for more back than was taken.
    assert now(run.agent).over == 0
    foreign!(run)
    Map.new(attempts, &{&1.id, {&1.state, &1.order_id}})
  end

  defp one_each!(run, attempts) do
    # A cart is one order, whichever attempts paid it.
    of_cart = for %{order_id: "" <> id, cart_id: cart} <- attempts, uniq: true, do: {cart, id}
    assert length(of_cart) == length(Enum.uniq_by(of_cart, &elem(&1, 0))), "a cart has two orders"

    # The orders were told once each that their money came by one attempt.
    told = for {id, said} when said in [:ok, :part] <- Orders.said(run.orders), do: id
    settled = for %{state: :settled, order_id: id} <- attempts, do: id
    assert Enum.sort(told) == Enum.sort(settled)

    # A sale can be paid at one place at a time.
    payable = for attempt <- attempts, Moves.payable?(attempt), do: attempt.cart_id
    assert payable == Enum.uniq(payable), "two attempts of a cart can be paid"
  end

  defp order!(run, cart, order, attempts, payments) do
    # It is the cart as the buyer saw it as they pressed.
    assert [first] = Enum.filter(attempts, &(&1.order_id == order.id and &1.for_order_id == nil)),
           "an order of no attempt, or of two"

    assert first.cart_id == cart
    assert first.total_minor == @prices[Snapshot.of(first).custom["cart"]]

    for %{state: :settled} = attempt <- attempts, attempt.order_id == order.id do
      payment = Enum.find(payments, &(&1.id == attempt.payment_id))
      assert payment.order_id == order.id
      {asked, taken} = books(run, payment)
      assert asked == attempt.total_minor, "settled by another sum"
      assert taken > 0, "settled, and nothing was taken"

      if {order.id, :part} not in Orders.said(run.orders),
        do: assert(taken == attempt.total_minor, "settled, and not all of it was taken")
    end

    if Pay.paid_in_full?(first), do: paid!(run, order.id, first, payments)
  end

  defp paid!(run, id, first, payments) do
    has = for payment <- payments, payment.order_id == id, do: net(run, payment)
    assert Enum.sum(has) >= first.total_minor, "paid in full, says who?"
    refute Enum.any?(payments, &(&1.order_id == id and &1.disputed))
  end

  # What the one that took the money says of a payment: what was asked and what it took.
  defp books(_run, %{provider: "offline"} = payment),
    do: {Pay.amount(payment).minor, Pay.Figures.taken(payment)}

  defp books(run, payment) do
    kept = now(run.agent).payments[payment.provider_id]
    {kept["amount"], Provider.taken(kept)}
  end

  defp net(run, payment) do
    {_asked, taken} = books(run, payment)
    taken - refunded(run, payment)
  end

  defp refunded(_run, %{provider: "offline"} = payment), do: Pay.refunded(payment).minor
  defp refunded(run, payment), do: now(run.agent).payments[payment.provider_id][:refunded] || 0

  # The other shop hears of every sale here, and none of them is its own to touch.
  defp foreign!(run) do
    theirs = payments(run.other)
    assert Enum.all?(theirs, &(&1.needs == :not_from_shop and &1.order_id == nil))
    assert needs_you(run.other) == []
  end

  # Never a step back. What was over comes back by a person's word, or when its own order's money came after all.
  defp never_back!(%{state: state}, {state, _order}, _payments), do: :ok

  defp never_back!(attempt, {was, order}, payments) do
    assert attempt.state in reachable(was), "#{was} became #{attempt.state}"

    if was in [:superseded, :closed] and order == nil do
      payment = Enum.find(payments, &(&1.id == attempt.payment_id))
      assert payment.accepted_at, "#{was} was paid, and no person said so"
    end
  end

  defp reachable(state, seen \\ []) do
    next = Moves.paths()[state] -- seen
    Enum.uniq(next ++ Enum.flat_map(next, &reachable(&1, [state | next ++ seen])))
  end

  # --- what can happen ------------------------------------------------------------------------------

  # The number of a row counts from the newest, so an event nearly always finds one.
  defp nth, do: frequency([{4, constant(0)}, {2, constant(1)}, {1, integer(0..9)}])
  defp cart, do: frequency([{3, constant(:mara)}, {1, constant(:tom)}])
  defp version, do: member_of(Map.keys(@prices))

  defp events do
    frequency([
      {7,
       tuple({constant(:press), cart(), member_of([:same, :next]), member_of(@ways), nested()})},
      {2, tuple({constant(:change), cart(), version()})},
      {7, tuple({constant(:pay), nth(), pays()})},
      {5, tuple({constant(:tell), nth(), member_of([:once, :twice, :silent])})},
      {2, tuple({constant(:two_tabs), cart()})},
      {6, tuple({constant(:job), member_of([:well, :well, :well, :crash, :another, :sold_out])})},
      {2, tuple({constant(:return), nth()})},
      {1, tuple({constant(:line), member_of([false, false, true, :lost])})},
      {1, tuple({constant(:expire), nth()})},
      {2, tuple({constant(:accept), nth(), member_of([:well, :another, :sold_out])})},
      {1, tuple({constant(:give_back), nth()})},
      {2, tuple({constant(:refund), nth(), integer(1..6000), member_of(["a", "b", "c"])})},
      {1, tuple({constant(:dispute), nth()})},
      {1, tuple({constant(:mode), member_of([:test, :live, :live])})},
      {2, tuple({constant(:hold), boolean()})},
      {4, tuple({constant(:later), later(), nth()})},
      {2, tuple({constant(:by_hand), member_of([:mark_paid, :mark_paid, :cancel]), nth()})},
      {3, tuple({constant(:rest), cart(), member_of([0, 0, 2000]), member_of(@ways)})},
      {1, tuple({constant(:closes), boolean()})}
    ])
  end

  # A buyer pays what is asked, is declined, or somebody makes a payment of another sum with our reference.
  defp pays, do: frequency([{8, constant(:well)}, {1, constant(:declined)}, {1, constant(:less)}])

  defp later, do: member_of(["succeeded", "canceled", :part])

  # What may happen while the provider answers.
  defp nested do
    frequency([
      {5, constant(nil)},
      {1, tuple({constant(:change), version()})},
      {1, constant({:pay_now})},
      {1, constant({:press_again})}
    ])
  end

  # --- one step of a run ----------------------------------------------------------------------------

  defp step({:press, who, which, way, nested}, run) do
    run = if which == :next, do: next(run, who), else: run
    set(run.agent, during: nested && fn page -> during(nested, page, who, run) end)
    _answer = pressed(run, who, way)
    set(run.agent, during: nil)
    worked(run.world)
    # A change that came while it was opened is the buyer's cart now.
    version = Agent.get(run.meanwhile, & &1[who])
    if version && version != run.carts[who].version, do: changed(run, who, version), else: run
  end

  defp step({:change, who, version}, run) do
    :ok = Pay.cart_changed(site_id(run.world), run.carts[who].id, version)

    # Nothing of the old cart can be paid any more, but for what was paid already.
    for %{for_order_id: nil} = old <- attempts(run.world),
        old.cart_id == run.carts[who].id and Moves.payable?(old) and old.cart_version != version do
      assert Enum.any?(payments(run.world), &(&1.reference == old.id))
    end

    changed(run, who, version)
  end

  defp step({:pay, nth, how}, run) do
    with_nth(run, :pages, nth, fn page ->
      case how do
        :well -> Provider.pay(run.agent, page)
        :less -> Provider.pay(run.agent, page, %{"amount" => 1})
        :declined -> declined(run, page)
      end
    end)
  end

  # The buyer pays, and before the shop hears of it pays the next attempt in another tab. The shop hears both and works.
  defp step({:two_tabs, who}, run) do
    Enum.reduce(
      [
        {:closes, false},
        {:press, who, :next, "stripe:card", nil},
        {:press, who, :next, "stripe:card", nil},
        {:pay, 1, :well},
        {:pay, 0, :well},
        {:tell, 0, :once},
        {:job, :well},
        {:tell, 1, :once},
        {:accept, 0, :another}
      ],
      run,
      &step/2
    )
  end

  defp step({:tell, nth, how}, run),
    do: with_nth(run, :payments, nth, &told(run, &1, how, now(run.agent).down))

  defp step({:job, how}, run) do
    Orders.next(run.orders, how(how))
    works(run)
    Orders.next(run.orders, nil)
    run
  end

  defp step({:return, nth}, run) do
    with %Checkout{} = checkout <- newest(attempts(run.world), nth),
         {:ok, now} <- Pay.refresh(checkout),
         do: Pay.place_order(now)

    run
  end

  defp step({:line, down}, run) do
    set(run.agent, down: down)
    %{run | lost?: run.lost? or down == :lost}
  end

  defp step({:closes, can?}, run) do
    set(run.agent, closes: can?)
    Map.update!(run, :closed?, &(&1 and can?))
  end

  defp step({:expire, nth}, run) do
    with_nth(run, :pages, nth, fn page ->
      if now(run.agent).pages[page].status == "open",
        do: put(run.agent, :pages, page, %{status: "expired"})
    end)
  end

  defp step({:give_back, nth}, run),
    do: with_payment(run, nth, &Pay.give_back(&1, as(run.world)))

  defp step({:refund, nth, minor, reference}, run) do
    with_payment(run, nth, &Pay.refund(&1, usd(minor), reference: reference, by: "mara"))
  end

  defp step({:accept, nth, how}, run) do
    Orders.next(run.orders, how(how))
    with_payment(run, nth, &Pay.accept(&1, as(run.world)))
    Orders.next(run.orders, nil)
    run
  end

  defp step({:dispute, nth}, run) do
    with_nth(run, :payments, nth, fn id ->
      payment = now(run.agent).payments[id]

      if payment["status"] == "succeeded" do
        charge =
          Map.merge(%{"object" => "charge", "id" => "ch_" <> id}, payment["latest_charge"] || %{})

        put(run.agent, :payments, id, %{"latest_charge" => Map.put(charge, "disputed", true)})
      end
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

  # The held money is taken, a part of it, or let go. One that was let go or declined can come after all.
  defp step({:later, how, nth}, run) do
    with_nth(run, :payments, nth, fn id ->
      case {now(run.agent).payments[id]["status"], how} do
        {"requires_capture", :part} ->
          put(run.agent, :payments, id, %{"status" => "succeeded", "amount_received" => 1000})

        {"requires_capture", status} ->
          put(run.agent, :payments, id, %{"status" => status})

        {gone, "succeeded"} when gone in ["canceled", "requires_payment_method"] ->
          put(run.agent, :payments, id, %{"status" => "succeeded"})
          completed(run, id)

        _it_is_over ->
          :ok
      end
    end)
  end

  # A person says that the money came by hand, or that it never will.
  defp step({:by_hand, action, nth}, run) do
    waits = run.world |> payments() |> Enum.filter(&(&1.provider == "offline"))
    payment = newest(waits, nth)
    if payment, do: Ash.update(payment, %{}, [action: action] ++ as(run.world))
    worked(run.world)
    run
  end

  # The order costs more now, or its money was let go: the buyer is asked for the rest.
  defp step({:rest, who, dearer, way}, run) do
    cart = run.carts[who].id

    with %{total: total} = order <- Orders.all(run.orders)[cart] do
      now = %{order | total: usd(total.minor + dearer)}
      Orders.costs(run.orders, cart, now.total)
      :ok = Pay.order_changed(site_id(run.world), now)
      owed = Pay.figures(site_id(run.world), order.id, now.total).to_ask

      with {:ok, %{checkout: checkout}} <- rest(run.world, now, way) do
        assert checkout.total_minor == owed.minor
        worked(run.world)
      end
    end

    run
  end

  defp how(:well), do: nil
  defp how(:sold_out), do: {:refuse, "The mug is sold out."}
  defp how(other), do: other

  defp next(run, who), do: update_in(run.carts[who].attempt, &(&1 + 1))

  defp changed(run, who, version) do
    Agent.update(run.meanwhile, &Map.delete(&1, who))

    if version == run.carts[who].version,
      do: run,
      else: put_in(next(run, who).carts[who].version, version)
  end

  defp pressed(run, who, way, more \\ 0) do
    %{id: id, version: version, attempt: attempt} = run.carts[who]

    press(run.world, %{
      way: way,
      cart_id: id,
      cart_version: version,
      attempt: attempt + more,
      costs: @prices[version],
      snapshot: bought(@prices[version], "USD", %{custom: %{"cart" => version}})
    })
  end

  defp declined(run, page) do
    id =
      Provider.pay(run.agent, page, %{
        "status" => "requires_payment_method",
        "last_payment_error" => %{}
      })

    # The page is still there for another card.
    if id, do: put(run.agent, :pages, page, %{status: "open"})
  end

  defp told(run, id, :once, false), do: tell(run, id)
  defp told(run, id, :twice, false), do: for(_time <- 1..2, do: tell(run, id))
  defp told(run, id, :silent, false), do: dies(run, id)
  defp told(_run, _id, _how, _no_line), do: :ok

  # A page whose payment went through takes no other, as at a provider.
  defp completed(run, payment) do
    for {page, %{status: "open", payment: ^payment}} <- now(run.agent).pages,
        do: put(run.agent, :pages, page, %{status: "complete"})
  end

  # Both shops have their address at the provider, so both hear.
  defp tell(run, id) do
    Provider.tell(run.world, run.agent, id)
    Provider.tell(run.other, run.agent, id)
  end

  # The payment's row is written, and what heard of it died before it did anything.
  defp dies(run, id) do
    said = now(run.agent).payments[id]
    known = Enum.find(payments(run.world), &(&1.provider_id == id))
    word = %{"succeeded" => "paid", "canceled" => "canceled"}[said["status"]]
    simple? = said["amount_received"] == nil and said["latest_charge"] == nil

    if known && word && simple? && known.status in [:authorized, :failed],
      do: silently(run.world, id, status: word)
  end

  defp works(run) do
    ExUnit.CaptureLog.capture_log(fn ->
      for checkout <- attempts(run.world),
          do: Ash.update!(checkout, %{}, action: :tend, authorize?: false)

      drives(run.world)
    end)
  end

  defp during({:change, version}, _page, who, run) do
    Agent.update(run.meanwhile, &Map.put(&1, who, version))
    Pay.cart_changed(site_id(run.world), run.carts[who].id, version)
  end

  # The buyer pays, the shop hears it and the order is there, before we read the provider's first answer.
  defp during({:pay_now}, page, _who, run) do
    id = Provider.pay(run.agent, page)

    if now(run.agent).down == false do
      Provider.tell(run.world, run.agent, id)
      drives(run.world)
    end
  end

  defp during({:press_again}, _page, who, run), do: pressed(run, who, "stripe:card", 1)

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

  # --- the run ---------------------------------------------------------------------------------------

  # Many runs, by LIFE_RUNS, take longer than a test may.
  @tag timeout: 1_200_000
  property "whatever happens, in whatever order: money, orders and notices agree, and nothing goes back" do
    check all events <- list_of(events(), min_length: 10, max_length: 40),
              max_runs: String.to_integer(System.get_env("LIFE_RUNS") || "20") do
      events |> Enum.reduce({open(), %{}}, &played/2) |> settled_down!()
    end
  end

  defp open do
    world = shop()
    world = if @by_hand, do: connected(world, "offline", mode: :live), else: world

    %{
      world: world,
      other: world |> shop(:matcha),
      carts: Map.new(@carts, &{&1, %{id: Ecto.UUID.generate(), version: "v1", attempt: 1}}),
      closed?: true,
      lost?: false,
      agent: Provider.start(),
      orders: Orders.open(world, &usd(@prices[&1.custom["cart"]])),
      meanwhile: Agent.start_link(fn -> %{} end) |> elem(1)
    }
  end

  defp played(event, {run, before}) do
    run = step(event, run)
    {run, rules!(run, before)}
  end

  # The line is back, every message came and the job ran: nothing is lost, and nothing that ended can be paid.
  defp settled_down!({run, before}) do
    set(run.agent, down: false, closes: true, during: nil)
    for {payment, _said} <- now(run.agent).payments, do: tell(run, payment)
    for _again <- 1..2, do: works(run)
    rules!(run, before)

    asks = Enum.map(needs_you(run.world), & &1.id)
    attempts = attempts(run.world)

    for payment <- payments(run.world), do: known!(run, payment, asks, attempts)
    for payment <- payments(run.world), do: told!(payment, asks, attempts)

    known = for %{provider: "stripe"} = payment <- payments(run.world), do: payment.provider_id

    assert Enum.sort(known) ==
             run.agent |> now() |> Map.fetch!(:payments) |> Map.keys() |> Enum.sort()

    if run.closed? and not run.lost?, do: closed!(run, attempts)
  end

  # A page that can be paid is of an attempt that can be. One whose address never reached us, or that the provider could
  # not end, is the exception, and its payment is a notice.
  defp closed!(run, attempts) do
    mine = for attempt <- attempts, Moves.payable?(attempt), do: attempt.checkout_id
    open = for {id, %{status: "open"}} <- now(run.agent).pages, do: id
    assert open -- mine == []
  end

  # The job is done with each payment, and the reason a person reads is what is true of it.
  defp told!(payment, asks, attempts) do
    said = "#{payment.provider}, #{payment.status}, #{payment.needs}"
    assert payment.drive_at == nil, "the job never ends with a payment: #{said}"
    of = Enum.find(attempts, &(&1.payment_id == payment.id))

    if payment.order_id != nil and payment.status in [:failed, :canceled] and
         payment.key_set == :live do
      assert of.state == :closed

      assert payment.needs == :money_gone and payment.id in asks,
             "an order lost its money, and nobody is told"
    end
  end

  # Real money the store has is in an order that knows it, or on the page where a person decides.
  defp known!(run, %{key_set: :live} = payment, asks, attempts) do
    attempt = Enum.find(attempts, &(&1.payment_id == payment.id))

    cond do
      net(run, payment) <= 0 -> :ok
      payment.order_id == nil -> assert payment.id in asks, "money that no person is told of"
      true -> assert attempt.state == :settled, "money came, and its order was not told"
    end
  end

  defp known!(_run, _of_a_trial, _asks, _attempts), do: :ok
end
