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
          total: total, tax: tax, lines: lines, success_url: thanks, cancel_url: checkout_page, email: cart.email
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

  ## When the money arrives

  The payment's row (`MishkaCommerce.Pay.Payment`) is written and mishka_pay's `mishka_pay:payment:changed` tells
  it (or `refresh/1`, as the buyer comes back). **An order counts as paid only by `settle/3`**, given the stored checkout. `paid_in_full?/1` asks later,
  whether that is still so.

  ## Money given back

  `refund/3` uses the keys the payment was made with, whatever the store changed since. Its `reference` is the id
  of the refund's own row, so a job that runs twice gives the money back once. Call it outside a transaction.

  ## What goes wrong

  Every function answers `{:error, sentence}`, a text for the person who sees it, with nothing of the provider's
  in it. What the provider said is in telemetry, by the name of its error.

  ## Telemetry

    * `[:mishka_cms, :commerce_pay, :checkout | :capture | :refund, :start | :stop | :exception]`, spans with `%{site_id:, provider:,
      key_set:}`, and on `:stop` an `outcome:`, `:ok` or the name of the error;
    * `[:mishka_cms, :commerce_pay, :settle]`, `%{count: 1}`, `%{site_id:, provider:, checkout_id:, payment_id:,
      outcome:}`: the answer of the gate, `:ok` or the reason it refused. No amount is in it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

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

  alias MishkaCommerce.Pay.{Tending, Way, WayInfo}

  alias MishkaCommerce.Plugin.PayWay
  alias MishkaPay.Provider

  @event [:mishka_cms, :commerce_pay]
  @by_hand "offline"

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
    * `:total` - a `MishkaCommerce.Money`, what the buyer pays
    * `:tax` - the `MishkaCommerce.Pay.TaxAnswer` that is in the total, or `nil` when
      `MishkaCommerce.Pay.Tax.calculate/3` said the store collects none. It has to be said
    * `:lines` - `%{name:, quantity:, unit: Money}` each, shown on the provider's page (optional)
    * `:success_url`, `:cancel_url` - where the buyer comes back
    * `:delivery` - what the buyer chose, for a way that asks (`c:MishkaCommerce.Plugin.PayWay.fits?/2`)
    * `:email`, `:language`, `:expires_at`, `:customer_name` - when they are known

  It answers the `:url` to send the buyer to and the stored `:checkout`, which `settle/3` takes. Call it outside
  a transaction.
  """
  @spec checkout(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def checkout(
        site_id,
        %{way: key, cart_version: _, total: %Money{minor: minor}, tax: tax} = asked
      )
      when minor > 0 do
    with %WayInfo{} = way <- Enum.find(ways(site_id, sale(asked)), gone(), &(&1.key == key)),
         :ok <- taxed(tax, site_id, asked, way.key_set),
         {:ok, checkout} <- terms(way, site_id, asked) do
      open(checkout, way, asked)
    end
  end

  def checkout(_site_id, %{cart_version: _version, total: _total, tax: _tax}),
    do: {:error, gettext("There is nothing to pay.")}

  defp gone, do: {:error, gettext("This way to pay is not offered now. Pick another one.")}

  defp sale(asked), do: %{total: asked.total, delivery: asked[:delivery]}

  # No tax is an answer only while the store has no tax service. One that is broken sells nothing.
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

  defp terms(way, site_id, asked) do
    Opening.terms(site_id, %{
      cart_id: asked.cart_id,
      cart_version: asked.cart_version,
      attempt: asked.attempt,
      way: way.key,
      provider: way.provider,
      key_set: way.key_set,
      total_minor: asked.total.minor,
      currency: asked.total.currency,
      by_hand: way.by_hand,
      hold: hold?(way, site_id)
    })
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
  defdelegate cart_changed(site_id, cart_id, version), to: Opening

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

  # Held on the card until the order ships, where the store asked for it and the provider can.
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

    case whole? and sum == total.minor do
      true -> Enum.map(lines, &item(&1.name, &1.quantity, &1.unit))
      false -> [item(gettext("Your order"), 1, total)]
    end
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

  @doc false
  def not_open, do: gettext("This checkout is not open.")

  @doc """
  Decides whether `payment` pays `order`, against the attempt as it was stored. It is the only way an order counts as
  paid. `order` says what the order is: its `:id`, `:cart_id`, `:cart_version` and `:total`.

    * `{:ok, checkout}` - paid in full, now, and for this order. It says so once: ship it, count it;
    * `{:already, checkout}` - it said so before, for the same payment and order. Do nothing again;
    * `{:held, checkout}` - the money is held on the card and not taken. Place the order, and ask again after
      `capture/1`;
    * `{:waiting, checkout}` - a person of the store marks it paid later. Place the order, unpaid;
    * `{:error, reason}` - it does not, and there must be no order by it. About the payment: `:another_store`,
      `:another_checkout`, `:another_provider`, `:another_key_set`, `:another_currency`, `:another_amount`,
      `:another_order` (it paid another one), `:paid_twice` (the cart has an order with another payment),
      `:superseded`, `:closed`, `:given_back`, `:refunded`, `:partly_taken`, `:disputed`, `:not_paid`, `:gone`.
      About the order: `:another_cart`, `:cart_changed`, `:another_total`.

  Everything is read again and locked, so two callers at once get one `:ok`. Call it in the transaction that writes
  the order: both are written or neither is, and until then the payment has its notice. The order is a test order when
  `checkout.key_set` is `:test`.
  """
  @spec settle(Checkout.t(), Payment.t(), Settling.order()) ::
          {:ok | :held | :waiting | :already, Checkout.t()} | {:error, atom()}
  def settle(
        %Checkout{} = checkout,
        %Payment{} = payment,
        %{id: _id, cart_id: _cart_id, cart_version: _version, total: %Money{}} = order
      ) do
    answer = Settling.settle(checkout, payment, order)

    meta = %{
      site_id: checkout.site_id,
      provider: checkout.provider,
      checkout_id: checkout.id,
      payment_id: payment.id,
      outcome: said(answer)
    }

    :telemetry.execute(@event ++ [:settle], %{count: 1}, meta)
    answer
  end

  defp said({:error, reason}), do: reason
  defp said({state, _checkout}), do: state

  @doc """
  Whether the order of a stored checkout is paid in full at this moment: settled, and nothing of it given back or
  disputed since. Ask it before what cannot be taken back, such as a download or a parcel.
  """
  @spec paid_in_full?(Checkout.t()) :: boolean()
  defdelegate paid_in_full?(checkout), to: Settling

  @doc """
  Takes the money of a payment that is held on the card (`status: :authorized`), all of it. The row is written
  when the provider tells.
  """
  @spec capture(Payment.t()) :: {:ok, MishkaPay.Payment.t()} | {:error, String.t()}
  def capture(%Payment{} = payment) do
    span(:capture, payment, fn ->
      MishkaPay.capture_payment(payment.provider, payment.provider_id, payment.tenant)
    end)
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
  @spec refund(Payment.t(), Money.t(), keyword()) ::
          {:ok, MishkaPay.Refund.t()} | {:error, String.t()}
  def refund(%Payment{} = payment, %Money{} = money, opts) do
    attrs =
      %{
        provider: payment.provider,
        tenant: payment.tenant,
        payment_id: payment.provider_id,
        amount: to_pay(money),
        reference: Keyword.fetch!(opts, :reference)
      }
      |> Map.merge(by_hand(payment, opts))

    case money.minor > 0 and money.currency == payment.currency do
      true -> span(:refund, payment, fn -> MishkaPay.refund(attrs) end)
      false -> {:error, gettext("Money goes back in the currency it was paid in.")}
    end
  end

  @doc """
  Lets the order of a payment be placed, though its attempt was replaced or ended, as the person in `opts`
  (`actor:`). `commerce:payment:accepted` then tells whoever places orders.
  """
  @spec accept(Payment.t(), keyword()) :: {:ok, Payment.t()} | {:error, term()}
  def accept(%Payment{} = payment, opts) do
    with {:ok, accepted} <- decided(payment, :accept, opts) do
      :ok = PluginRun.tell(Events.payment_accepted(), %{payment: accepted}, accepted.site_id)
      {:ok, accepted}
    end
  end

  @doc """
  Gives all that is left of a payment with no order back, as the person in `opts` (`actor:`). It is written first, so
  no order takes the payment meanwhile, and the same press again sends nothing twice. Final.
  """
  @spec give_back(Payment.t(), keyword()) :: {:ok, Payment.t()} | {:error, term()}
  def give_back(%Payment{} = payment, opts) do
    with {:ok, kept} <- decided(payment, :give_back, opts) do
      sent = send_back(kept)

      # What is true now is the answer: it may have been sent by an earlier press nobody heard the end of.
      case {Tending.read(kept), sent} do
        {{:ok, %{status: status} = now}, _sent} when status in [:refunded, :canceled] ->
          {:ok, now}

        {{:ok, now}, {:ok, _done}} ->
          {:ok, now}

        {{:error, _not_read}, {:ok, _done}} ->
          {:ok, kept}

        {_read, {:error, sentence}} ->
          {:error, sentence}
      end
    end
  end

  defp decided(payment, action, opts) do
    case Ash.update(payment, %{}, [action: action, tenant: payment.site_id] ++ opts) do
      {:ok, payment} ->
        {:ok, payment}

      {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Changes.StaleRecord{} | _]}} ->
        {:error, gettext("Somebody decided about this payment already. Look at it again.")}

      {:error, error} ->
        {:error, error}
    end
  end

  # Held money was never taken: it is let go. The payment's own id names the refund, so it is sent once.
  defp send_back(%{status: :authorized} = payment) do
    span(:refund, payment, fn ->
      MishkaPay.cancel_payment(payment.provider, payment.provider_id, payment.tenant)
    end)
  end

  defp send_back(payment) do
    left = payment |> amount() |> Money.subtract(refunded(payment))
    refund(payment, left, reference: payment.id, by: payment.given_back_by_id)
  end

  # Only a payment settled by hand says who gave the money back, and only a mishka_pay that has such
  # payments takes it.
  defp by_hand(%{provider: @by_hand}, opts),
    do: opts |> Keyword.take([:by, :note]) |> Map.new()

  defp by_hand(_payment, _opts), do: %{}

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

  # The shop asked wrongly, which is ours to repair and not the buyer's to understand.
  defp sentence(%MishkaPay.Errors.Invalid{}),
    do: gettext("The provider was asked for something it does not take. Tell the store about it.")

  defp sentence(_other),
    do: gettext("The provider could not be reached. Try again in a minute.")
end
