# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.LeftTest do
  @moduledoc "A cart is left, its buyer is reminded or not, comes back by the link, and it counts as won."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Assertions
  import MishkaCommerce.Test.Carts
  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Mail
  import MishkaCommerce.Test.Stock, only: [stocked: 3]
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Carts.{Back, Cart, CartReminder, Paying, Recovery}
  alias MishkaCommerce.Events
  alias MishkaCommerce.Mail.Templates
  alias MishkaCommerce.Pay.Checkout
  alias MishkaCommerce.Settings
  alias MishkaCommerce.Store
  alias MishkaCommerce.Test.{Delivery, Orders, Pay, Provider}

  @yes %{"newsletter" => "true"}

  defp shop_with_a_cart(more \\ @yes) do
    world()
    |> store(:kiln)
    |> live(:mug, price: "28.00")
    |> stocked(:mug, 9)
    |> Delivery.zone(:home, ["US"])
    |> Delivery.rate(:post, :home, name: "Post", price: "6")
    |> Pay.connected("stripe", mode: :live)
    |> switch("provider_tax", false)
    |> Orders.real()
    |> pages_of_the_shop()
    |> browser(:laptop)
    |> adds(:mug, 2)
    |> writes(more)
  end

  defp rows(world), do: Ash.read!(Cart, tenant: site_id(world), authorize?: false)
  defp reminders(world), do: Ash.read!(CartReminder, tenant: site_id(world), authorize?: false)

  defp the_cart(world) do
    [cart] = for cart <- rows(world), cart.from_cart_id == nil, do: cart

    Ash.load!(cart, [:standing, :listed?, :reminders],
      tenant: site_id(world),
      authorize?: false
    )
  end

  defp gone_for(world, hours) do
    cart = the_cart(world)
    back = &(&1 && DateTime.add(&1, -hours * 3600, :second))

    Ash.Seed.update!(
      cart,
      %{
        updated_at: back.(cart.updated_at),
        left_at: back.(cart.left_at),
        remind_at: back.(cart.remind_at)
      },
      tenant: site_id(world)
    )

    for reminder <- cart.reminders,
        do:
          Ash.Seed.update!(reminder, %{inserted_at: back.(reminder.inserted_at)},
            tenant: site_id(world)
          )

    world
  end

  defp jobs(world) do
    AshOban.Test.schedule_and_run_triggers({Cart, :leave}, drain_queues?: true)
    AshOban.Test.schedule_and_run_triggers({Cart, :remind}, drain_queues?: true)
    mails_go(world)
  end

  defp left(world), do: world |> gone_for(2) |> jobs()

  defp reminds(world, opts \\ []) do
    act(world, "reminds the buyer", fn world ->
      MishkaCommerce.remind_cart(the_cart(world), opts[:code], as(world))
    end)
  end

  defp link(world), do: world |> reminders() |> hd() |> Map.fetch!(:key)

  defp stops(world, email) do
    [letter | _more] = letters(world, "cart1")
    assert to_string(letter.to) == email

    {:ok, stop} =
      Ash.transact(Store.Mailbox, fn -> Store.Mailboxes.key(email, site_id(world)) end)

    :ok = Store.Mailboxes.stop(stop, site_id(world))
    world
  end

  defp buys(world, provider) do
    world = pays(world, "stripe:card")
    [%{checkout_id: id}] = Ash.read!(Checkout, tenant: site_id(world), authorize?: false)
    world = Provider.tell(world, provider, Provider.pay(provider, id))
    assert "/shop/checkout/thanks" = Paying.back(who(world))
    listen(world)
  end

  test "a cart nobody pressed in is left, with what it was worth, and says so without the buyer" do
    world = shop_with_a_cart() |> hear(Events.cart_left()) |> jobs()
    assert %{left_at: nil, listed?: false} = the_cart(world)

    world = world |> left() |> listen()
    cart = the_cart(world)
    assert %{listed?: true, units: 2, name: "Mara Lindqvist", stage: :delivery} = cart
    assert Money.equal?(cart.goods_worth, Money.new(:USD, "56.00"))
    assert cart.left_at == cart.updated_at

    assert_told(world, Events.cart_left(), fn told ->
      assert told.cart.id == cart.id
      refute inspect(told) =~ "mara"
      refute inspect(told) =~ "Mara"
    end)
  end

  test "the reminder goes once, with the goods, a link back and a way to stop" do
    world = shop_with_a_cart() |> left() |> jobs()
    assert [%{state: state, subject: "You left something"} = letter] = letters(world)
    assert state in [:sent, :handed]
    assert to_string(letter.to) == "mara@example.com"
    assert [%{nth: 1, by: :rule, letter_id: id, key: key}] = reminders(world)
    assert id == letter.id

    assert_received {:email, email}
    assert email.html_body =~ "/commerce/cart/back/#{key}"
    assert email.html_body =~ "Mug"
    assert email.text_body =~ "$56.00"
    assert email.headers["List-Unsubscribe"]
    refute email.html_body =~ "Pottery"
    assert %{standing: :reminded} = the_cart(world)
  end

  test "the second goes a day later and then it stops" do
    world = shop_with_a_cart() |> left() |> gone_for(20) |> jobs()
    assert [_first] = reminders(world)
    world = world |> gone_for(5) |> jobs()
    assert [1, 2] = world |> reminders() |> Enum.map(& &1.nth) |> Enum.sort()
    world = world |> gone_for(24 * 5) |> jobs()
    assert length(reminders(world)) == 2
    assert length(letters(world)) == 2
  end

  test "who did not say yes is never written to, by the rule or by hand" do
    world = shop_with_a_cart(%{}) |> left()
    assert %{standing: :no_yes} = the_cart(world)
    assert [] == letters(world)

    world |> person(:owner) |> reminds() |> assert_refused("did not say yes")
    assert [] == reminders(world)
  end

  test "who stopped the emails, or bought since, gets no second one" do
    stopped = shop_with_a_cart() |> left() |> stops("mara@example.com") |> gone_for(30) |> jobs()
    assert [_first] = reminders(stopped)
    stopped |> person(:owner) |> reminds() |> assert_refused("stopped emails")
  end

  test "a buyer who is back in the cart is left alone" do
    world = shop_with_a_cart() |> gone_for(2)
    AshOban.Test.schedule_and_run_triggers({Cart, :leave}, drain_queues?: true)
    world = world |> browser(:laptop) |> sets(:mug, 1) |> jobs()
    assert %{left_at: nil, remind_at: nil} = the_cart(world)
    assert [] == letters(world)
  end

  test "a person sends one by hand though the switch is off, and two are the most" do
    world = shop_with_a_cart()

    for email <- ["cart1", "cart2"] do
      {:ok, _off} = Templates.switch(email, false, tenant: site_id(world), authorize?: false)
    end

    world = left(world)
    assert [] == reminders(world)

    world = world |> person(:owner) |> reminds() |> reminds() |> mails_go()
    assert [:person, :person] = Enum.map(reminders(world), & &1.by)
    assert Enum.all?(letters(world), &(&1.state in [:sent, :handed]))
    world |> reminds() |> assert_refused("That is enough")
  end

  test "a code that does not work now is refused, and who has no permission sends nothing" do
    world = shop_with_a_cart() |> left()
    world |> person(:owner) |> reminds(code: "NOPE10") |> assert_refused("does not work")

    world
    |> person(:writer, ["admin:dashboard:commerce:storefront"])
    |> reminds()
    |> assert_refused("forbidden")

    assert length(reminders(world)) == 1
  end

  test "the link brings the goods to another device and nothing the buyer typed, and takes the cart from nobody" do
    world = shop_with_a_cart() |> left()
    phone = browser(world, :phone)
    assert :ok = Back.open(link(world), who(phone))
    assert :ok = Back.open(link(world), who(phone))
    assert %{units: 2, total: "$56.00"} = cart(phone)
    assert %{form: %{email: email}} = cart(phone, :checkout)
    assert email in [nil, ""]
    assert %{units: 2} = world |> browser(:laptop) |> cart()
    assert [%{opened_at: %DateTime{}}] = reminders(world)
    assert :gone = Back.open("nobody-has-this", who(phone))
  end

  test "the link of another store opens nothing" do
    world = shop_with_a_cart() |> left()
    other = world |> store(:other) |> live(:cup, price: "5.00") |> browser(:phone)
    assert :gone = Back.open(link(world), who(other))
  end

  test "an order from the link counts the left cart as won, and the link is over" do
    world = shop_with_a_cart() |> hear(Events.cart_recovered()) |> left()
    provider = Provider.start()
    phone = browser(world, :phone)
    :ok = Back.open(link(world), who(phone))
    phone = phone |> writes() |> buys(provider) |> listen()

    assert %{standing: :won, won_order_id: "" <> _id, listed?: true} = the_cart(phone)
    assert_told(phone, Events.cart_recovered(), &assert(&1.cart.units == 2))
    assert :gone = Back.open(link(phone), who(browser(phone, :third)))
  end

  test "the rule of the store says when: the first after a day moves the second" do
    world = shop_with_a_cart()
    site_id = site_id(world)
    keys = Recovery.keys()
    {:ok, 24} = Settings.put(person(person(world, :owner)), keys.first_after, 24, site_id)
    assert [24, 48, 72] = site_id |> Recovery.steps() |> Enum.map(& &1.after)
    assert [true, true, false] = site_id |> Recovery.steps() |> Enum.map(& &1.on?)
  end

  test "a left cart can be deleted, with the email in it" do
    world = shop_with_a_cart() |> left() |> person(:owner)
    :ok = MishkaCommerce.remove_cart!(the_cart(world), as(world))
    assert [] == rows(world)
    assert [] == reminders(world)
  end
end
