# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Paying do
  @moduledoc """
  The press that makes an order of a cart, and the way back from the page of a provider.

      Paying.pay(who, %{"way" => "stripe:card", "seen" => "…"})
      #=> {:leave, "https://…"}   to the page of the provider
      #=> {:go, "/en/shop/checkout/thanks"}
      #=> {:stay, %Shown{}}       with what the buyer has to look at

  ## In what order

  The cart is priced again from nothing. What the buyer wrote is looked at, and then whether the sum is the one they saw (`seen`): another one
  is shown and they press once more, so nobody pays a sum they did not read. The plugins of `commerce:checkout:before_start` are asked. Then, with the
  cart locked and only if nothing changed it meanwhile, the units are held and the try to pay gets its number. The provider is asked last,
  outside of it all.

  ## Once

  A try is named by what is asked: this cart as it is, this way, this sum. Pressed twice, in two tabs or after a lost connection it is the same
  try, so the provider opens one page (`MishkaCommerce.Pay.checkout/2`) and there is one hold. Another way or another sum is the next
  try and ends the one before. A try whose page ran out is made anew, once.

  The page of a provider stands half an hour at least, so the units are held as long as it can be paid and a little longer.

  The order itself is written by `MishkaCommerce.Pay.place_order/1`, one a cart, whoever comes first: the buyer, the provider's message or the job.

  ## Coming back

  `back/1` looks at the try of this visitor's own cart. There is no id in the address, so an address somebody copied shows nothing. It asks the
  provider once, since a buyer is often back before its message is.
  """

  require Ash.Query

  alias MishkaCommerce.{Buyers, Carts, Events, Pay, PluginRun, Settings, Stock}

  alias MishkaCommerce.Carts.{
    Cart,
    Form,
    Limits,
    Places,
    Pricing,
    Rows,
    Shown,
    Snapshot,
    Who,
    Words
  }

  alias MishkaCommerce.Orders.Taking
  alias MishkaCommerce.Pay.{Checkout, Placing}
  alias MishkaCommerce.Storefront.Address

  @event [:mishka_cms, :commerce_carts, :press]
  @longest_page 35
  @spare 5

  @type answer :: {:go, String.t()} | {:leave, String.t()} | {:stay, Shown.t()}

  @doc "Pays the open cart of `who`. `typed` has the `way` and the sum they `seen`."
  @spec pay(Who.t(), map()) :: answer()
  def pay(%Who{} = who, typed) do
    who = Who.known(who)
    done = with :ok <- Limits.press(who, :pay), do: who |> Rows.open() |> tried(who, typed)

    :telemetry.execute(@event, %{count: 1}, %{
      site_id: who.site_id,
      press: :pay,
      outcome: outcome(done)
    })

    case done do
      {way, url} when way in [:go, :leave] ->
        {way, url}

      stopped ->
        {:stay, Carts.shown(who, [depth: :checkout, all: true] ++ Carts.told(stopped, :pay))}
    end
  end

  defp outcome({way, _url}) when way in [:go, :leave], do: :ok
  defp outcome(stopped), do: Carts.outcome(stopped)

  defp tried(%{lines: [_ | _]} = cart, who, typed) do
    filled = Form.filled(cart, who)
    priced = Pricing.of(filled, who, :checkout)

    with :ok <- ready(filled, priced, who, typed),
         {:ok, way} <- way(priced, who.site_id, typed["way"]),
         {:ok, customer} <- welcome(filled, priced, who),
         {:ok, snapshot} <- snapshot(filled, priced, customer, who),
         {:ok, _asked} <- plugins(priced, way, who),
         {:ok, locked, attempt} <- held(filled, priced, way, who) do
      opened(locked, attempt, %{way: way, priced: priced, snapshot: snapshot, who: who})
    end
  end

  defp tried(_empty, who, _typed) do
    if Rows.done(who), do: {:go, thanks(who)}, else: {:refuse, Words.said(:empty)}
  end

  ## Whether it can be paid

  defp ready(cart, priced, %{site_id: site_id} = who, typed) do
    rules = Form.rules(site_id)

    cond do
      paused = Carts.paused(site_id) -> {:refuse, paused}
      Enum.any?(priced.lines, & &1.trouble) -> {:refuse, Words.said(:look_lines)}
      who.user == nil and not rules.guest -> {:refuse, Words.said(:account_first)}
      Form.wrong(cart, rules, Shown.kind(priced), :all) != %{} -> {:refuse, Words.said(:look)}
      true -> settled(priced, typed["seen"])
    end
  end

  defp settled(%{no_way: "" <> sentence}, _seen), do: {:refuse, sentence}
  defp settled(%{tax_state: :failed, tax_trouble: sentence}, _seen), do: {:refuse, sentence}

  defp settled(priced, seen) do
    cond do
      not Pricing.settled?(priced) -> {:refuse, Words.said(:pick_delivery)}
      priced.tax_state == :later -> {:refuse, Words.said(:look)}
      priced.seen != seen -> {:refuse, Words.said(:sum_changed)}
      true -> :ok
    end
  end

  defp way(%{sums: %{total: total}} = priced, site_id, key) do
    if Money.zero?(total) do
      {:ok, nil}
    else
      site_id
      |> Pay.ways(%{total: total, delivery: Pricing.delivery(priced)})
      |> Enum.find({:refuse, Words.said(:pick_way)}, &(&1.key == key))
      |> then(&if(is_struct(&1), do: {:ok, &1}, else: &1))
    end
  end

  defp welcome(cart, priced, who) do
    customer =
      case Buyers.open_account(who.user, who.site_id) do
        {:ok, customer} -> customer
        {:error, _a_guest_to_the_shop} -> nil
      end

    emails = Enum.uniq([cart.email, customer && to_string(customer.email)])
    place = if(Shown.kind(priced) == :parcel, do: Places.written(cart))

    if Enum.any?(emails, &(&1 && Buyers.blocked?(%{email: &1, address: place}, who.site_id))),
      do: {:refuse, Words.said(:not_taken)},
      else: {:ok, customer}
  end

  defp plugins(priced, way, who) do
    PluginRun.ask(
      Events.checkout_before_start(),
      %{
        lines:
          Enum.map(priced.bought, &Map.take(&1, [:product_id, :variant_id, :quantity, :unit])),
        total: priced.sums.total,
        currency: priced.currency,
        way: way && way.key,
        delivery: priced.picked && priced.picked.key,
        country: priced.place[:country],
        user_id: who.user && who.user.id
      },
      who.site_id
    )
  end

  ## What is bought, frozen

  defp snapshot(cart, %{sums: sums} = priced, customer, who) do
    cart
    |> bought_by(customer, who)
    |> Map.merge(sent(cart, priced))
    |> Map.merge(Map.take(sums, [:items, :discount, :tax_total, :total, :tax_included]))
    |> Map.merge(%{
      currency: priced.currency,
      lines: Enum.map(priced.bought, &Map.drop(&1, [:href, :was, :trouble])),
      tax: priced.tax && Map.take(priced.tax, [:service, :provider, :ref, :free]),
      discount_code: cart.code_id && cart.code,
      discounts: if(priced.applied.parts != [], do: priced.applied),
      custom: custom(cart)
    })
    |> Map.reject(fn {_name, value} -> value in [nil, ""] end)
    |> Snapshot.builder()
    |> case do
      {:ok, snapshot} -> {:ok, snapshot}
      {:error, _wrong} -> {:refuse, Words.said(:again)}
    end
  end

  defp bought_by(cart, customer, who) do
    %{
      language: who.visitor.language,
      email: cart.email,
      customer_id: customer && customer.id,
      customer_name: Places.written(cart)[:name] || (customer && customer.name)
    }
  end

  defp sent(cart, priced) do
    parcel? = Shown.kind(priced) == :parcel

    %{
      ship_to: if(parcel?, do: cart |> Places.written() |> with_phone(cart.phone)),
      delivery: Pricing.delivery(priced),
      delivery_price: Pricing.delivery_price(priced)
    }
  end

  defp with_phone(place, nil), do: place
  defp with_phone(place, phone), do: Map.put(place, :phone, phone)

  defp custom(cart) do
    [note: cart.note, phone: cart.phone]
    |> Enum.reject(fn {_name, value} -> is_nil(value) end)
    |> Map.new(fn {name, value} -> {Atom.to_string(name), value} end)
    |> then(&Map.merge(cart.custom, &1))
  end

  ## The hold and the number of the try

  defp held(cart, priced, way, who) do
    asked = Pricing.digest({cart.version, way && way.key, priced.seen})

    Placing.all_or_nothing(Cart, fn ->
      locked = Rows.lock!(cart)

      if locked.version == cart.version and locked.state == :open and not locked.done?,
        do: locked |> hold(priced, who.site_id) |> named(locked, asked),
        else: {:refuse, Words.said(:sum_changed)}
    end)
  end

  defp hold(%{id: id}, priced, site_id) do
    priced.bought
    |> Enum.map(&Map.take(&1, [:variant_id, :quantity]))
    |> Stock.hold(site_id, cart: id, minutes: page_minutes(site_id) + @spare)
  end

  defp named({:error, error}, _cart, _asked), do: short(error)

  defp named({:ok, _hold}, cart, asked) do
    tried = if cart.asked == asked, do: :same, else: :new
    {:ok, numbered(cart, asked), tried}
  end

  defp numbered(%{asked: asked} = cart, asked), do: cart

  defp numbered(cart, asked) do
    Rows.update!(cart, :system_keep, %{attempt: cart.attempt + 1, asked: asked, stage: :payment})
  end

  defp short(error) do
    case Taking.refusal(error) do
      {:refuse, _names_what_is_short} -> {:refuse, Words.said(:look_lines)}
      _another -> {:refuse, Words.said(:again)}
    end
  end

  defp page_minutes(site_id),
    do: max(Settings.get("commerce.stock.hold_minutes", site_id), @longest_page)

  ## The money

  defp opened(cart, tried, %{who: who} = asked) do
    case Pay.checkout(who.site_id, facts(cart, asked)) do
      {:ok, page} -> onward(page, asked)
      {:error, sentence} -> again(cart, tried, asked, sentence)
    end
  end

  defp again(cart, tried, %{who: who} = asked, sentence) do
    cond do
      Rows.done(who, cart.id) ->
        {:go, thanks(who)}

      tried == :same ->
        cart
        |> Rows.update!(:system_keep, %{attempt: cart.attempt + 1})
        |> opened(:new, asked)

      true ->
        {:refuse, sentence}
    end
  end

  defp facts(cart, %{way: way, priced: priced, snapshot: snapshot, who: who}) do
    until = DateTime.add(DateTime.utc_now(), page_minutes(who.site_id), :minute)

    %{
      cart_id: cart.id,
      cart_version: Rows.name(cart),
      attempt: cart.attempt,
      snapshot: snapshot,
      total: snapshot.total,
      tax: priced.tax,
      lines: Enum.map(priced.bought, &Map.take(&1, [:name, :quantity, :unit])),
      delivery: Pricing.delivery(priced),
      success_url: whole(who, "/commerce/checkout/return"),
      cancel_url: whole(who, "/commerce/checkout/cancel"),
      email: snapshot.email,
      customer_name: snapshot.customer_name,
      language: snapshot.language,
      expires_at: until
    }
    |> then(&if(way, do: Map.put(&1, :way, way.key), else: &1))
  end

  defp whole(%{site_id: site_id, visitor: %{language: language}}, path),
    do: "#{Address.base(site_id)}#{path}?#{URI.encode_query(l: language)}"

  defp onward(%{checkout: checkout, url: url}, %{who: who, way: way}) do
    if way == nil or way.by_hand do
      ordered(checkout, who)
    else
      {:leave, url}
    end
  end

  defp ordered(checkout, who) do
    with {:ok, checkout} <- looked_at(checkout),
         outcome when outcome in [:done, :later] <- Pay.place_order(checkout) do
      {:go, thanks(who)}
    else
      {:refused, sentence} -> {:refuse, sentence}
      {:error, sentence} -> {:refuse, sentence}
    end
  end

  defp looked_at(%{total: total} = checkout),
    do: if(Money.zero?(total), do: {:ok, checkout}, else: Pay.refresh(checkout))

  ## Coming back

  @doc "Where a buyer who comes back from the page of the provider goes on: to the thanks once there is money, else to the checkout."
  @spec back(Who.t()) :: String.t()
  def back(%Who{} = who) do
    if look(who), do: thanks(who), else: checkout(who)
  end

  @doc "Asks the provider about the last try of this person's cart. True once it is paid or on its way."
  @spec look(Who.t()) :: boolean()
  def look(%Who{} = who) do
    case last(who) do
      nil ->
        Rows.done(who) != nil

      checkout ->
        with {:ok, checkout} <- looked_at(checkout), do: Pay.place_order(checkout)
        Rows.done(who) != nil
    end
  end

  defp last(who) do
    case Rows.open(who) || Rows.done(who) do
      %{id: id, attempt: attempt} when attempt > 0 ->
        Checkout
        |> Ash.Query.filter(
          cart_id == ^id and is_nil(order_id) and state not in [:opening, :superseded]
        )
        |> Ash.Query.sort(attempt: :desc)
        |> Ash.Query.limit(1)
        |> Ash.read_one!(tenant: who.site_id, authorize?: false)

      _never_tried ->
        nil
    end
  end

  @doc "The buyer turned back on the page of the provider: what was held goes back on the shelf. Answers where they go on."
  @spec left(Who.t()) :: String.t()
  def left(%Who{} = who) do
    case Rows.open(who) do
      %{attempt: attempt} when attempt > 0 -> Rows.press(who, fn _cart -> :touched end)
      _nothing_opened -> :ok
    end

    checkout(who)
  end

  defp thanks(who), do: page(who, "commerce:thanks")
  defp checkout(who), do: page(who, "commerce:checkout")
  defp page(who, record), do: Address.page(who.visitor, record) || "/"
end
