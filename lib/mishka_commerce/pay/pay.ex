# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay do
  @moduledoc """
  Taking a store's money and giving it back, for the checkout, the orders and the returns. All of it goes
  through mishka_pay; nothing here knows a provider.

      [way | _others] = Pay.ways(site_id)

      {:ok, %{url: url, checkout: checkout}} =
        Pay.checkout(site_id, %{
          way: way.key, cart_id: cart.id, cart_version: cart.version, attempt: cart.checkout_attempt,
          snapshot: snapshot, total: total, tax: tax, lines: lines, success_url: thanks, cancel_url: checkout_page, email: cart.email
        })

  ## What a checkout keeps to

    * The way is looked up again at that moment. One that was turned off since the page was drawn is refused.
    * What is asked is written first (`MishkaCommerce.Pay.Checkout`): the store, the way, the set of keys the
      connection is in, the total and its currency. A payment made with test keys is no sale.
    * The provider is asked for `total`, the sum of the snapshot. When `lines` add up to anything else, one line
      with the total is sent instead, so a rounding or a discount never changes what the buyer pays.
    * Its `reference` is the id of that row: the same attempt asked twice opens one checkout, and one asked with
      another total or way is refused. Give it the next `attempt`, which ends the older ones.
    * The tax in the total was counted for this store and currency, with this set of keys, and not too long ago
      (`MishkaCommerce.Pay.Tax.holds?/3`).
    * What the buyer is asked for, what the order will say and the tax that was counted are one sum.
    * No tax is an answer only while the store has no tax service. One that is broken sells nothing.
    * The money is held on the card until the order ships where the store asked for it and the provider can.
    * While every provider of the store is still tried out, an order that costs nothing is a trial too.

  ## When the money arrives

  The payment's row (`MishkaCommerce.Pay.Payment`) is written and mishka_pay's `mishka_pay:payment:changed` tells
  it, or `refresh/1` as the buyer comes back. `MishkaCommerce.Pay.Driving` then gives it to the module that writes
  orders (`MishkaCommerce.Pay.Placing`), again and again until the money has its order. **An order counts as paid only by
  `settle/3`**, given the stored checkout. `figures/3` says later what of it is paid, given back and owed.

  ## Money given back

  `refund/3` uses the keys the payment was made with, whatever the store changed since. Its `reference` is the id
  of the refund's own row, so a job that runs twice gives the money back once. It never gives back more than was taken,
  whoever else gives back at the same moment (`MishkaCommerce.Pay.Refunding`).

  What asks a provider raises inside a transaction of the caller: `checkout/2`, `checkout_order/3`, `cart_changed/3`,
  `order_changed/2`, `refresh/1`, `place_order/1`, `capture/1`, `refund/3`, `accept/2` and `give_back/2`. Only `settle/3`
  belongs in one.

  What is true now is the answer: the money may have been sent by an earlier press nobody heard the end of. Held
  money was never taken, so it is let go. The payment's own id names its refund, so it is sent once. Only a payment
  settled by hand says who gave the money back.

  ## What goes wrong

  Every function answers `{:error, sentence}`, a text for the person who sees it, with nothing of the provider's
  in it. What the provider said is in telemetry, by the name of its error.

  A question the shop asked wrongly is ours to repair, so the buyer reads a plain sentence and not what was wrong
  with it.

  ## Telemetry

    * `[:mishka_cms, :commerce_pay, :checkout | :capture | :refund, :start | :stop | :exception]`, spans with `%{site_id:, provider:,
      key_set:}`, and on `:stop` an `outcome:`, `:ok` or the name of the error;
    * `[:mishka_cms, :commerce_pay, :settle]`, `%{count: 1}`, `%{site_id:, provider:, checkout_id:, payment_id:,
      outcome:}`: the answer of the gate, `:ok` or the reason it refused. No amount is in it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.{Events, Money, PluginRun, Settings}

  alias MishkaCommerce.Pay.{
    Checkout,
    Connection,
    Opening,
    Payment,
    Settling,
    Tax,
    TaxAnswer,
    Tenant
  }

  alias MishkaCommerce.Pay.{Driving, Figures, Keys, Moves, Refunding, Tending, Way, WayInfo}
  alias MishkaCommerce.Pay.Validations.ThroughPay

  alias MishkaCommerce.Plugin.PayWay
  alias MishkaPay.Provider

  @event [:mishka_cms, :commerce_pay]
  @free "free"

  @doc """
  The ways to pay the store's checkout offers now, in the order the store gave them. With the sale
  (`%{total: Money, delivery: map | nil}`) the ones that cannot pay it are left out.
  """
  @spec ways(String.t(), map() | nil) :: [WayInfo.t()]
  def ways(site_id, sale \\ nil) do
    connections = Map.new(connections(site_id), &{&1.provider, &1})

    for %{offered: true} = row <- rows(site_id),
        %{state: :on} = connection <- [connections[row.provider]],
        {:ok, _provider} <- [Provider.fetch(row.provider)],
        info = WayInfo.of(row, connection),
        info != nil,
        sale == nil or PayWay.fits?(row.provider, row.method, sale, site_id),
        do: info
  end

  defp rows(site_id),
    do: Ash.read!(Way, action: :in_order, tenant: site_id, authorize?: false)

  defp connections(site_id), do: Ash.read!(Connection, tenant: site_id, authorize?: false)

  @doc """
  Opens a checkout at the provider of `way`. It takes:

    * `:way` - the key of one of `ways/1`
    * `:cart_id`, `:cart_version`, `:attempt` - which cart, a name for what is in it now (another one for each
      change of what it holds or costs), and how many times it was tried
    * `:snapshot` - what is being bought, a `MishkaCommerce.Carts.Snapshot`: the order of this attempt is written from
      it (`MishkaCommerce.Carts.Snapshot.of/1` of the checkout), whatever the cart becomes meanwhile
    * `:total` - a `MishkaCommerce.Money`, what the buyer pays: the total of the snapshot, or it is refused
    * `:tax` - the `MishkaCommerce.Pay.TaxAnswer` that is in the total, or `nil` when
      `MishkaCommerce.Pay.Tax.calculate/3` said the store collects none. It has to be said
    * `:lines` - `%{name:, quantity:, unit: Money}` each, shown on the provider's page (optional)
    * `:success_url`, `:cancel_url` - where the buyer comes back
    * `:delivery` - what the buyer chose, for a way that asks (`c:MishkaCommerce.Plugin.PayWay.fits?/2`)
    * `:email`, `:language`, `:expires_at`, `:customer_name` - when they are known

  It answers the `:url` to send the buyer to and the stored `:checkout`, which `settle/3` takes. Call it outside
  a transaction.

  A cart that costs nothing needs no `:way` and asks no provider: the `:url` is nil, and `place_order/1` has its order
  written at once.
  """
  @spec checkout(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def checkout(
        site_id,
        %{way: key, cart_version: _, snapshot: %Snapshot{}, total: %Money{minor: minor}, tax: tax} =
          asked
      )
      when minor > 0 do
    :ok = Moves.outside!("checkout/2")

    with %WayInfo{} = way <- Enum.find(ways(site_id, sale(asked)), gone(), &(&1.key == key)),
         :ok <- taxed(tax, site_id, asked, way.key_set),
         :ok <- summed(asked),
         {:ok, checkout} <- terms(way, site_id, asked) do
      open(checkout, way, asked)
    end
  end

  def checkout(
        site_id,
        %{cart_version: _, snapshot: %Snapshot{}, total: %Money{minor: 0}, tax: tax} = asked
      ) do
    :ok = Moves.outside!("checkout/2")
    way = %{key: @free, provider: @free, by_hand: false, key_set: free_key_set(site_id)}

    with :ok <- taxed(tax, site_id, asked, way.key_set),
         :ok <- summed(asked),
         {:ok, checkout} <- Opening.terms(site_id, cart_terms(way, false, asked)) do
      Opening.open(checkout, %{})
    end
  end

  def checkout(_site_id, %{
        cart_version: _version,
        snapshot: %Snapshot{},
        total: _total,
        tax: _tax
      }),
      do: {:error, gettext("There is nothing to pay.")}

  defp free_key_set(site_id) do
    modes = for %{state: :on, mode: mode} <- connections(site_id), do: mode
    if modes != [] and Enum.all?(modes, &(&1 == :test)), do: :test, else: :live
  end

  @doc """
  Opens a checkout that pays an order there already is, for what is still owed on it: one whose money was let go, one
  that was made dearer, one of which only a part was taken. `order` says its `:id` and its `:total` now, without what
  the buyer sent back, and `test: true` when it is a test order. A real order is paid with live keys and a test order with
  test keys, whatever mode the provider is in by now: the other pair opens nothing.

  `asked` has the `:way`, `:success_url`, `:cancel_url` and what else `checkout/2` shows the provider. Asked twice it is
  one checkout, and another way ends the one before. What is still held or waited for is not asked for again.
  """
  @spec checkout_order(
          String.t(),
          %{:id => String.t(), :total => Money.t(), optional(atom()) => any()},
          map()
        ) ::
          {:ok, map()} | {:error, String.t()}
  def checkout_order(site_id, %{id: _id, total: %Money{} = total} = order, %{way: key} = asked) do
    :ok = Moves.outside!("checkout_order/3")
    figures = figures(site_id, order.id, total, own_keys(order))
    asked = Map.merge(asked, %{total: figures.to_ask, lines: nil})

    with true <- figures.to_ask.minor > 0 || nothing(),
         %WayInfo{} = way <- Enum.find(ways(site_id, sale(asked)), gone(), &(&1.key == key)),
         :ok <- own_money(way, own_keys(order)),
         terms = way_terms(way, hold?(way, site_id), total.currency),
         {:ok, checkout} <- Opening.order_terms(site_id, order, terms) do
      open(checkout, way, %{asked | total: Checkout.total(checkout)})
    end
  end

  defp own_keys(%{test: true}), do: :test
  defp own_keys(_real), do: :live

  defp own_money(%{key_set: keys}, keys), do: :ok

  defp own_money(_way, :live),
    do: {:error, gettext("This order is real, and this way to pay is in test mode.")}

  defp own_money(_way, :test),
    do: {:error, gettext("This is a test order, and this way to pay takes real money.")}

  defp nothing, do: {:error, gettext("There is nothing to pay.")}

  @doc """
  The order `order` costs something else now, or was cancelled (a total of nothing): what was opened to pay it is ended
  when it asks for another sum than is owed. Call it after commit.
  """
  @spec order_changed(String.t(), %{
          :id => String.t(),
          :total => Money.t(),
          optional(atom()) => any()
        }) :: :ok
  def order_changed(site_id, order) do
    :ok = Moves.outside!("order_changed/2")
    Opening.order_changed(site_id, order)
  end

  @doc """
  What of the order `order_id`, which costs `total` now, is paid, given back, on its way and owed
  (`MishkaCommerce.Pay.Figures`). `key_set` counts the money of those keys alone.
  """
  @spec figures(String.t(), String.t(), Money.t(), :test | :live | nil) :: Figures.t()
  defdelegate figures(site_id, order_id, total, key_set \\ nil), to: Figures, as: :of

  defp summed(%{snapshot: bought, total: total, tax: tax}) do
    if Snapshot.total(bought) == total and tax_in(bought) == counted(tax),
      do: :ok,
      else: {:error, gettext("The total of this cart has to be worked out again.")}
  end

  defp tax_in(%{tax_minor: 0}), do: {0, nil}
  defp tax_in(%{tax_minor: minor, tax_included: included}), do: {minor, included}

  defp counted(%TaxAnswer{tax_minor: minor, in_prices: in_prices}) when minor > 0,
    do: {minor, in_prices}

  defp counted(_no_tax), do: {0, nil}

  defp gone, do: {:error, gettext("This way to pay is not offered now. Pick another one.")}

  defp sale(asked), do: %{total: asked.total, delivery: asked[:delivery]}

  defp taxed(nil, site_id, _asked, _key_set) do
    case Tax.service(site_id) do
      {:off, _sentence} -> :ok
      {:ok, _service} -> count_again()
      {:broken, _for_the_seller} -> {:error, Tax.not_now()}
    end
  end

  defp taxed(%TaxAnswer{} = tax, site_id, asked, key_set) do
    sale = %{cart_id: asked.cart_id, currency: asked.total.currency, key_set: key_set}
    if Tax.holds?(tax, site_id, sale), do: :ok, else: count_again()
  end

  defp count_again, do: {:error, gettext("The tax of this cart has to be worked out again.")}

  defp terms(way, site_id, asked),
    do: Opening.terms(site_id, cart_terms(way, hold?(way, site_id), asked))

  defp cart_terms(way, hold, asked) do
    asked
    |> Map.take([:cart_id, :cart_version, :attempt])
    |> Map.put(:snapshot, kept(asked))
    |> Map.put(:total_minor, asked.total.minor)
    |> Map.merge(way_terms(way, hold, asked.total.currency))
  end

  defp kept(%{snapshot: bought, tax: nil}), do: Snapshot.dump(bought)

  defp kept(%{snapshot: bought, tax: %TaxAnswer{} = tax}) do
    who = Map.take(tax, [:service, :provider, :ref, :free])
    Snapshot.dump(%{bought | tax: who})
  end

  defp way_terms(way, hold, currency) do
    %{
      way: way.key,
      provider: way.provider,
      key_set: way.key_set,
      currency: currency,
      by_hand: way.by_hand,
      hold: hold
    }
  end

  defp open(checkout, way, asked) do
    attrs = checkout |> attrs(way, asked) |> Map.reject(fn {_name, value} -> value == nil end)
    Opening.open(checkout, attrs)
  end

  @doc """
  The cart is not what it was, so its older attempts must not be paid any more: they are ended, at the provider too,
  where it can. Call it, after commit, whenever `version` becomes another one: a line, a code, a delivery, a price.
  An attempt that has its money is left alone, since the buyer paid what was asked.
  """
  @spec cart_changed(String.t(), String.t(), String.t()) :: :ok
  def cart_changed(site_id, cart_id, version) do
    :ok = Moves.outside!("cart_changed/3")
    Opening.cart_changed(site_id, cart_id, version)
  end

  defp attrs(checkout, way, asked) do
    %{
      provider: checkout.provider,
      tenant: Tenant.name(checkout.site_id, checkout.key_set),
      mode: :payment,
      items: items(asked),
      reference: checkout.id,
      metadata: %{
        "cart_id" => checkout.cart_id,
        "site_id" => checkout.site_id,
        "key_set" => to_string(checkout.key_set)
      },
      success_url: asked.success_url,
      cancel_url: asked[:cancel_url],
      customer: customer(asked),
      locale: asked[:language],
      expires_at: asked[:expires_at],
      payment_methods: way.method && [way.method],
      capture: if(checkout.hold, do: :manual)
    }
  end

  defp hold?(way, site_id) do
    Settings.get("commerce.pay.capture_when_sent", site_id) == true and
      match?({:ok, _provider}, Provider.capable(way.provider, :capture))
  end

  defp customer(%{email: email} = asked) when is_binary(email) do
    case asked[:customer_name] do
      nil -> %{email: email}
      name -> %{email: email, name: name}
    end
  end

  defp customer(_nobody), do: nil

  defp items(%{total: total} = asked) do
    lines = Map.get(asked, :lines) || []
    sum = Enum.reduce(lines, 0, &(&2 + &1.unit.minor * &1.quantity))
    whole? = Enum.all?(lines, &(&1.unit.minor > 0 and &1.unit.currency == total.currency))

    if whole? and sum == total.minor,
      do: Enum.map(lines, &item(&1.name, &1.quantity, &1.unit)),
      else: [item(gettext("Your order"), 1, total)]
  end

  defp item(name, quantity, unit),
    do: %{name: name, quantity: quantity, amount: to_pay(unit)}

  @doc "An amount of the shop as mishka_pay takes it. One below zero is a mistake in the code and raises."
  @spec to_pay(Money.t()) :: Elixir.Money.t()
  def to_pay(%Money{} = money) do
    {:ok, money} = Money.to_pay(money)
    money
  end

  @doc """
  Reads a stored attempt at its provider, for the page a buyer comes back to: a payment on it is written as a message
  would have, whichever comes first. Whoever has its id may be anybody: compare its `cart_id` with the visitor's
  before showing a thing.
  """
  @spec refresh(Checkout.t()) :: {:ok, Checkout.t()} | {:error, String.t()}
  defdelegate refresh(checkout), to: Tending

  @doc """
  Has the order of an attempt written now, for the page a buyer comes back to: after `refresh/1`, or at once for one that
  costs nothing. The job does the same later, so nothing is lost when it is not called or answers `:later`.
  """
  @spec place_order(Checkout.t()) :: :done | :later | {:refused, String.t()}
  def place_order(%Checkout{} = checkout) do
    :ok = Moves.outside!("place_order/1")
    now = Moves.now(checkout)

    case {now, money_of(now)} do
      {%{total_minor: 0}, _none} -> placed_free(now)
      {_checkout, nil} -> :later
      {_checkout, payment} -> Driving.drive(payment)
    end
  end

  defp placed_free(checkout) do
    case Driving.place(checkout, nil) do
      :not_owed -> :later
      outcome -> outcome
    end
  end

  defp money_of(%{id: id, site_id: site_id}) do
    Payment
    |> Ash.Query.filter(reference == ^id)
    |> Ash.Query.sort(provider_created_at: :desc, id: :desc)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.find(&(Driving.todo(&1) != nil))
  end

  @doc false
  def not_open, do: gettext("This checkout is not open.")

  @doc """
  Decides whether `payment` pays `order`, against the attempt as it was stored. It is the only way an order counts as
  paid. `order` says what the order is: its `:id`, `:cart_id`, `:cart_version` and `:total`.

    * `{:ok, checkout}` - paid in full, now, and for this order. It says so once: ship it, count it;
    * `{:part, checkout}` - its money was taken, but not all of it is there: a part was captured, or some went back
      before. It says so once too. `figures/3` says what is owed, and `checkout_order/3` asks for it;
    * `{:already, checkout}` - it said so before, for the same payment and order. Do nothing again;
    * `{:held, checkout}` - the money is held on the card and not taken. Place the order, and ask again after
      `capture/1`;
    * `{:waiting, checkout}` - a person of the store marks it paid later. Place the order, unpaid;
    * `{:error, reason}` - it does not, and there must be no order by it. About the payment: `:another_store`,
      `:another_checkout`, `:another_provider`, `:another_key_set`, `:another_currency`, `:another_amount`,
      `:another_order` (it paid another one), `:paid_twice` (the cart has an order with another payment, or the order
      owes nothing any more),
      `:superseded`, `:closed`, `:given_back`, `:refunded`, `:partly_taken`, `:disputed`, `:not_paid`, `:gone`.
      About the order: `:another_cart`, `:cart_changed`, `:another_total`.

  Everything is read again and locked, so two callers at once get one `:ok`. Call it in the transaction that writes
  the order: both are written or neither is, and until then the payment has its notice. The order is a test order when
  `checkout.key_set` is `:test`.

  The payment is nil for an attempt that costs nothing. For one that pays an order there already is, only the `:id` and
  the `:total` of the order are compared.

  A row of the cart or the order is locked before this is called, never after: the order of the locks is the cart, its
  attempts, then the payments (`MishkaCommerce.Pay.Moves`).
  """
  @spec settle(Checkout.t(), Payment.t() | nil, Settling.order()) :: Settling.answer()
  def settle(
        %Checkout{} = checkout,
        payment,
        %{id: _id, cart_id: _cart_id, cart_version: _version, total: %Money{}} = order
      )
      when is_struct(payment, Payment) or payment == nil do
    answer = Settling.settle(checkout, payment, order)

    meta = %{
      site_id: checkout.site_id,
      provider: checkout.provider,
      checkout_id: checkout.id,
      payment_id: payment && payment.id,
      outcome: said(answer)
    }

    :telemetry.execute(@event ++ [:settle], %{count: 1}, meta)
    answer
  end

  defp said({:error, reason}), do: reason
  defp said({state, _checkout}), do: state

  @doc """
  Whether the order of a stored checkout is paid in full at this moment, for what it cost when it was placed: settled,
  by one payment or by several, and nothing of it given back or disputed since. Ask it before what cannot be taken
  back, such as a download or a parcel. An order that costs something else now asks `figures/3`.
  """
  @spec paid_in_full?(Checkout.t()) :: boolean()
  defdelegate paid_in_full?(checkout), to: Settling

  @doc """
  Takes the money of a payment that is held on the card (`status: :authorized`), all of it, and tells its order. Money
  with no order, or that somebody gives back, is not taken.
  """
  @spec capture(Payment.t()) :: {:ok, MishkaPay.Payment.t()} | {:error, String.t()}
  def capture(%Payment{} = payment) do
    :ok = Moves.outside!("capture/1")

    case Settling.payment(payment.id, payment.site_id) do
      %{order_id: "" <> _, given_back_at: nil} = now -> take(now)
      _no_order -> {:error, gettext("This money has no order, so it is not taken.")}
    end
  end

  defp take(payment) do
    with {:ok, _taken} = taken <-
           span(:capture, payment, fn ->
             MishkaPay.capture_payment(payment.provider, payment.provider_id, payment.tenant)
           end) do
      _or_by_the_job = with {:ok, now} <- Tending.read(payment), do: Driving.drive(now)
      taken
    end
  end

  @doc "What a payment is for, as the shop counts money."
  @spec amount(Payment.t()) :: Money.t()
  def amount(%Payment{} = payment), do: money(payment.amount, payment.currency)

  @doc "What was given back of it."
  @spec refunded(Payment.t()) :: Money.t()
  def refunded(%Payment{} = payment), do: money(payment.amount_refunded, payment.currency)

  defp money(amount, currency) do
    {:ok, money} = MishkaPay.Money.new(amount, currency)
    Money.from_pay(money)
  end

  @doc """
  Gives `money` of a payment back, all or a part. `reference:` is the id of the refund's row and is needed;
  `by:` is the id of the person who does it, needed for a payment settled by hand, and `note:` why.
  """
  @spec refund(Payment.t(), Money.t() | :all, keyword()) ::
          {:ok, MishkaPay.Refund.t()} | {:error, String.t()}
  def refund(%Payment{} = payment, money, opts) when is_struct(money, Money) or money == :all do
    :ok = Moves.outside!("refund/3")
    reference = Keyword.fetch!(opts, :reference)

    case Refunding.ask(payment, money, reference) do
      {:ask, minor} -> sent(payment, minor, reference, opts)
      {:done, refund} -> {:ok, refund}
      {:error, sentence} -> {:error, sentence}
    end
  end

  defp sent(payment, minor, reference, opts) do
    {:ok, money} = Money.new(minor, payment.currency)

    attrs =
      Map.merge(
        %{
          provider: payment.provider,
          tenant: payment.tenant,
          payment_id: payment.provider_id,
          amount: to_pay(money),
          reference: reference
        },
        by_hand(payment, opts)
      )

    span(:refund, payment, fn ->
      answer = MishkaPay.refund(attrs)
      :ok = Refunding.answered(payment, reference, answer)
      answer
    end)
  end

  @doc """
  Has the order of a payment placed, though its attempt was replaced or ended, as the person in `opts` (`actor:`): the
  order of exactly what the buyer paid for. When a thing in it cannot be sold any more the answer is the sentence that
  says so, nothing is accepted, and the money can still be given back.
  """
  @spec accept(Payment.t(), keyword()) :: {:ok, Payment.t()} | {:error, term()}
  def accept(%Payment{} = payment, opts) do
    :ok = Moves.outside!("accept/2")

    with {:ok, accepted} <- decided(payment, :accept, opts),
         :ok <- ordered(accepted) do
      :ok = PluginRun.tell(Events.payment_accepted(), %{payment: accepted}, accepted.site_id)
      {:ok, Settling.payment(accepted.id, accepted.site_id)}
    end
  end

  defp ordered(payment) do
    case {Driving.drive(payment), Settling.payment(payment.id, payment.site_id)} do
      {{:refused, sentence}, now} ->
        :ok = now |> Settling.write(:system_unaccept, %{}) |> Settling.arrived()
        {:error, sentence}

      {_no_order, %{needs: :paid_twice} = now} ->
        _not_accepted = Settling.write(now, :system_unaccept, %{})
        {:error, gettext("Its order is paid by another payment. Give the money back.")}

      {_no_order, %{order_id: nil} = now} ->
        if waits?(now), do: :ok, else: not_whole(now)

      _placed ->
        :ok
    end
  end

  defp waits?(payment), do: Driving.todo(payment) != nil

  defp not_whole(payment) do
    _not_accepted = Settling.write(payment, :system_unaccept, %{})

    {:error,
     gettext(
       "This money is not all there: the buyer's bank asks for it back, or a part of it went back. No order can be made of it."
     )}
  end

  @doc """
  Gives all that is left of a payment with no order back, as the person in `opts` (`actor:`). It is written first, so
  no order takes the payment meanwhile, and the same press again sends nothing twice. Final.
  """
  @spec give_back(Payment.t(), keyword()) :: {:ok, Payment.t()} | {:error, term()}
  def give_back(%Payment{} = payment, opts) do
    :ok = Moves.outside!("give_back/2")

    with {:ok, kept} <- decided(payment, :give_back, opts) do
      sent = send_back(kept)
      went(Tending.read(kept), sent, kept)
    end
  end

  defp went({:ok, %{status: status} = now}, _sent, _kept) when status in [:refunded, :canceled],
    do: {:ok, now}

  defp went({:ok, now}, {:ok, _done}, _kept), do: {:ok, now}
  defp went({:error, _not_read}, {:ok, _done}, kept), do: {:ok, kept}
  defp went(_read, {:error, sentence}, _kept), do: {:error, sentence}

  defp decided(payment, action, opts) do
    how = [action: action, tenant: payment.site_id, context: ThroughPay.context()]

    case Ash.update(payment, %{}, how ++ opts) do
      {:ok, payment} ->
        {:ok, payment}

      {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Changes.StaleRecord{} | _]}} ->
        {:error, gettext("Somebody decided about this payment already. Look at it again.")}

      {:error, error} ->
        {:error, error}
    end
  end

  defp send_back(%{status: :authorized} = payment) do
    span(:refund, payment, fn ->
      MishkaPay.cancel_payment(payment.provider, payment.provider_id, payment.tenant)
    end)
  end

  defp send_back(payment),
    do: refund(payment, :all, reference: payment.id, by: payment.given_back_by_id)

  defp by_hand(%{provider: provider}, opts) do
    if Keys.by_hand?(provider),
      do: opts |> Keyword.take([:by, :note]) |> Map.new(),
      else: %{}
  end

  @doc false
  def span(name, %{site_id: site_id, provider: provider, key_set: key_set}, fun) do
    meta = %{site_id: site_id, provider: provider, key_set: key_set}

    :telemetry.span(@event ++ [name], meta, fn ->
      answer = fun.()
      {worded(answer), Map.put(meta, :outcome, outcome(answer))}
    end)
  end

  defp outcome({:ok, _done}), do: :ok
  defp outcome({:error, %module{}}), do: module |> Module.split() |> List.last()
  defp outcome({:error, _other}), do: "error"

  @doc """
  The sentence a person reads for an error of mishka_pay. What the provider wrote can name an account or a key,
  so it is never shown.
  """
  @spec worded({:ok, term()} | {:error, term()}) :: {:ok, term()} | {:error, String.t()}
  def worded({:ok, _done} = ok), do: ok
  def worded({:error, sentence}) when is_binary(sentence), do: {:error, sentence}
  def worded({:error, error}), do: {:error, sentence(error)}

  defp sentence(%MishkaPay.Errors.MissingCredentials{}),
    do: gettext("The keys of this provider are missing or cannot be read. Save them again.")

  defp sentence(%MishkaPay.Errors.Declined{}), do: gettext("The bank declined the payment.")

  defp sentence(%MishkaPay.Errors.Unsupported{}),
    do: gettext("This provider cannot do that.")

  defp sentence(%MishkaPay.Errors.Rejected{code: "tax_not_set_up"}),
    do: gettext("The tax service of your provider is not turned on yet.")

  defp sentence(%MishkaPay.Errors.Rejected{status: status}) when status == 429 or status >= 500,
    do: gettext("The provider has trouble right now. Try again in a minute.")

  defp sentence(%MishkaPay.Errors.Rejected{}),
    do: gettext("The provider refused it. Look at its own page for the reason.")

  defp sentence(%MishkaPay.Errors.Invalid{}),
    do: gettext("The provider was asked for something it does not take. Tell the store about it.")

  defp sentence(_other),
    do: gettext("The provider could not be reached. Try again in a minute.")
end
