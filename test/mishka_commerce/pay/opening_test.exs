# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.OpeningTest do
  # Rows of the table in docs/handoffs/2026-12-22-getting-paid.md that a random run seldom meets, or whose words count.
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Pay, only: [bought: 1, connected: 3, payments: 1]
  import MishkaCommerce.Test.Shop, only: [sent_back: 3]

  alias MishkaCommerce.{Events, Money, Pay}
  alias MishkaCommerce.Pay.{Checkout, Moves}
  alias MishkaCommerce.Test.Provider

  @ordered "This cart is ordered already."
  @changed "This checkout has changed. Go back to your cart and try again."
  @coming "Your payment is on its way to the store. Wait a moment."

  defp usd(minor), do: Money.new(minor, "USD") |> elem(1)

  defp shop(mode \\ :test) do
    world() |> store(:kiln) |> connected("stripe", mode: mode) |> switch("provider_tax", false)
  end

  defp press(world, cart, more \\ %{}) do
    asked = %{
      way: "stripe:card",
      cart_id: cart,
      cart_version: "v1",
      attempt: 1,
      total: usd(5000),
      tax: nil,
      success_url: "https://shop.test/a",
      cancel_url: "https://shop.test/b"
    }

    asked = Map.merge(asked, more)
    Pay.checkout(site_id(world), Map.put(asked, :snapshot, bought(asked.total.minor)))
  end

  defp opened(world, cart, more \\ %{}) do
    {:ok, %{checkout: checkout}} = press(world, cart, more)
    checkout
  end

  defp attempts(world),
    do: Checkout |> Ash.read!(tenant: site_id(world), authorize?: false) |> Enum.sort_by(& &1.id)

  defp order(checkout) do
    %{
      id: Ecto.UUID.generate(),
      cart_id: checkout.cart_id,
      cart_version: checkout.cart_version,
      total: Checkout.total(checkout)
    }
  end

  defp paid(world, provider, checkout) do
    id = Provider.pay(provider, checkout.checkout_id)
    Provider.tell(world, provider, id)
    Enum.find(payments(world), &(&1.provider_id == id))
  end

  defp cart, do: Ecto.UUID.generate()

  describe "what comes while the provider still answers" do
    test "a payment that settled meanwhile stays settled, and the buyer is told" do
      world = shop()
      provider = Provider.start()

      Provider.set(provider,
        during: fn page ->
          Provider.tell(world, provider, Provider.pay(provider, page))
          [checkout] = attempts(world)
          assert checkout.state == :opening
          assert {:ok, _settled} = Pay.settle(checkout, hd(payments(world)), order(checkout))
        end
      )

      assert {:error, @ordered} = press(world, cart())
      assert [%{state: :settled, order_id: "" <> _}] = attempts(world)
      assert [%{needs: nil}] = payments(world)
    end

    test "a cart that changed meanwhile leaves no page that can be paid" do
      world = shop()
      provider = Provider.start()
      cart = cart()
      change = fn _page -> Pay.cart_changed(site_id(world), cart, "v2") end
      Provider.set(provider, during: change)

      assert {:error, @changed} = press(world, cart)
      assert [%{state: :superseded, to_close: []}] = attempts(world)
      assert ["expired"] = provider |> Provider.now() |> statuses()
    end

    test "the same attempt pressed twice has one page" do
      world = shop()
      provider = Provider.start()
      cart = cart()
      test = self()
      Provider.set(provider, during: fn _page -> send(test, press(world, cart)) end)

      # The two ask for other places to come back to, so the provider makes two pages.
      answer = press(world, cart, %{success_url: "https://shop.test/other"})
      assert_received {:ok, %{url: kept}}
      assert {:ok, %{url: ^kept}} = answer
      assert ["expired", "open"] = provider |> Provider.now() |> statuses() |> Enum.sort()
      assert {:ok, %{url: ^kept}} = press(world, cart)
    end
  end

  defp statuses(%{pages: pages}), do: for({_id, page} <- pages, do: page.status)

  describe "an attempt that is over" do
    test "is ended at the provider, again and again until it answers" do
      world = shop()
      provider = Provider.start()
      cart = cart()
      old = opened(world, cart)

      Provider.set(provider, down: true)
      :ok = Pay.cart_changed(site_id(world), cart, "v2")
      assert %{state: :superseded, to_close: [page]} = Moves.now(old)
      assert page == old.checkout_id

      Ash.update!(Moves.now(old), %{}, action: :tend, authorize?: false)
      assert %{to_close: [^page]} = Moves.now(old)

      Provider.set(provider, down: false)
      Ash.update!(Moves.now(old), %{}, action: :tend, authorize?: false)
      assert %{to_close: []} = Moves.now(old)
      assert ["expired"] = provider |> Provider.now() |> statuses()
    end

    test "and is paid all the same waits for a person, who lets its order be placed" do
      world = shop(:live) |> person(:owner) |> person(:clerk, ["admin:dashboard:commerce:order"])
      provider = Provider.start()
      Provider.set(provider, closes: false)
      cart = cart()
      old = opened(world, cart)
      new = opened(world, cart, %{cart_version: "v2", attempt: 2, total: usd(9000)})
      payment = paid(world, provider, old)

      # The cheaper old payment settles neither the dearer new order nor its own by itself.
      assert payment.needs == :superseded
      assert {:error, :another_checkout} = Pay.settle(new, payment, order(new))
      assert {:error, :superseded} = Pay.settle(old, payment, order(old))

      assert [%{id: id}] =
               world |> person(:owner) |> as() |> MishkaCommerce.payments_that_need_you!()

      assert id == payment.id

      world
      |> person(:clerk)
      |> act("accepts", &Pay.accept(payment, as(&1)))
      |> assert_forbidden()

      world = person(world, :owner)
      world = hear(world, Events.payment_accepted())
      assert {:ok, %{accepted_at: %DateTime{}} = accepted} = Pay.accept(payment, as(world))
      assert_receive {:heard, _event, %{payment: %{id: ^id}}}
      assert accepted.accepted_by_id == as(world)[:actor].id
      assert {:ok, %{state: :settled}} = Pay.settle(old, accepted, order(old))
      assert %{state: :superseded} = Moves.now(new)
      assert [] = MishkaCommerce.payments_that_need_you!(as(world))
      assert {:error, @ordered} = press(world, cart, %{attempt: 3})
    end

    test "or is given back: once, and never to an order after that" do
      world = shop(:live) |> person(:owner)
      provider = Provider.start()
      Provider.set(provider, closes: false)
      cart = cart()
      old = opened(world, cart)
      _new = opened(world, cart, %{cart_version: "v2", attempt: 2})
      payment = paid(world, provider, old)

      Provider.set(provider, down: true)
      assert {:ok, %{status: :paid}} = sent_back(world, payment, as(world))
      # Not sent yet, but no order may take it now.
      world |> act("accepts", &Pay.accept(payment, as(&1))) |> assert_refused("already")
      Provider.set(provider, down: false)

      assert {:ok, %{status: :refunded}} = sent_back(world, payment, as(world))
      world |> act("gives it back", &Pay.give_back(payment, as(&1))) |> assert_refused("already")
      assert %{refunded: 5000} = Provider.now(provider).payments[payment.provider_id]
      assert {:error, :given_back} = Pay.settle(old, payment, order(old))
    end
  end

  test "two attempts of a cart that are both paid are one order and one notice" do
    world = shop(:live) |> person(:owner)
    provider = Provider.start()
    Provider.set(provider, closes: false)
    cart = cart()
    old = opened(world, cart)
    new = opened(world, cart, %{attempt: 2})
    first = paid(world, provider, new)
    assert {:ok, _settled} = Pay.settle(new, first, order(new))

    second = paid(world, provider, old)
    assert second.needs == :paid_twice
    assert {:error, :paid_twice} = Pay.settle(old, second, order(old))
    world |> act("accepts", &Pay.accept(second, as(&1))) |> assert_refused("already")
    assert {:ok, _sent} = Pay.give_back(second, as(world))
    assert Pay.paid_in_full?(new)
  end

  test "a buyer who paid is not sent to pay again, and coming back is as good as the message" do
    world = shop()
    provider = Provider.start()
    cart = cart()
    checkout = opened(world, cart)
    Provider.pay(provider, checkout.checkout_id)

    # No message came. The next press finds the payment.
    assert {:error, @coming} = press(world, cart)
    assert [%{needs: :no_order, status: :paid} = payment] = payments(world)
    assert {:error, @coming} = press(world, cart, %{attempt: 2, cart_version: "v2"})
    :ok = Pay.cart_changed(site_id(world), cart, "v2")
    assert {:ok, %{state: :open} = now} = Pay.refresh(checkout)
    assert [_one] = payments(world)
    assert {:ok, %{state: :settled}} = Pay.settle(now, payment, order(now))
  end

  test "an order whose held money is let go is closed, and a person puts it away" do
    world = shop(:live) |> person(:owner) |> setting("commerce.pay.capture_when_sent", true)
    provider = Provider.start()
    checkout = opened(world, cart())
    payment = paid(world, provider, checkout)
    assert {:held, _held} = Pay.settle(checkout, payment, order(checkout))
    assert [] = MishkaCommerce.payments_that_need_you!(as(world))

    Provider.put(provider, :payments, payment.provider_id, %{"status" => "canceled"})
    Provider.tell(world, provider, payment.provider_id)
    assert %{state: :closed} = Moves.now(checkout)

    assert [%{needs: :money_gone} = gone] =
             MishkaCommerce.payments_that_need_you!(as(world))

    assert {:ok, _gone} = MishkaCommerce.put_payment_away(gone, as(world))
    assert [] = MishkaCommerce.payments_that_need_you!(as(world))
  end

  test "a payment of nobody's here is kept, and nobody is asked about it" do
    world = shop(:live) |> person(:owner)
    provider = Provider.start()
    {:ok, _open} = press(world, cart())

    for {id, reference} <- [{"pi_a", Ecto.UUID.generate()}, {"pi_b", nil}] do
      Provider.put(provider, :payments, id, %{
        "id" => id,
        "amount" => 100,
        "metadata" => if(reference, do: %{"mishka_pay_reference" => reference}, else: %{}),
        "created" => System.system_time(:second),
        set: :live
      })

      Provider.tell(world, provider, id)
    end

    assert %{"pi_a" => :not_from_shop, "pi_b" => :not_from_shop} =
             world |> payments() |> Map.new(&{&1.provider_id, &1.needs})

    assert [] = MishkaCommerce.payments_that_need_you!(as(world))
  end

  test "an answer the provider was asked for earlier never replaces a later one" do
    world = shop()
    provider = Provider.start()
    checkout = opened(world, cart())
    payment = paid(world, provider, checkout)

    early = %{provider: "stripe", payment_id: payment.provider_id, tenant: payment.tenant}
    scope = [tenant: site_id(world), authorize?: false]
    slow = Ash.Changeset.for_create(Pay.Payment, :sync, early, scope)
    Provider.put(provider, :payments, payment.provider_id, %{"status" => "canceled"})
    Provider.tell(world, provider, payment.provider_id)
    assert [%{status: :canceled}] = payments(world)

    # The slow one was asked first, and its old answer arrives now.
    Provider.put(provider, :payments, payment.provider_id, %{"status" => "succeeded"})
    _skipped = Ash.create(slow)
    assert [%{status: :canceled}] = payments(world)
  end
end
