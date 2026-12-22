# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay do
  @moduledoc """
  Taking a store's money and giving it back, for the checkout, the orders and the returns. All of it goes
  through mishka_pay; nothing here knows a provider.

      [way | _others] = Pay.ways(site_id)

      {:ok, %{url: url}} =
        Pay.checkout(site_id, %{
          way: way.key, cart_id: cart.id, attempt: cart.checkout_attempt,
          total: total, lines: lines, success_url: thanks, cancel_url: checkout, email: cart.email
        })

  ## What a checkout keeps to

    * It uses the set of keys the connection is in at that moment, and says which in its answer (`key_set`). A
      payment made with test keys is no sale.
    * The provider is asked for `total`, the sum of the snapshot. When `lines` add up to anything else, one line
      with the total is sent instead, so a rounding or a discount never changes what the buyer pays.
    * Its `reference` is `"<cart_id>:<attempt>"`: the same attempt asked twice opens one checkout.

  When the money arrives, the payment's row (`MishkaCommerce.Pay.Payment`) is written and mishka_pay's
  `mishka_pay:payment:changed` tells it. **Ask `settles?/2` before an order counts as paid.**

  ## Money given back

  `refund/3` uses the keys the payment was made with, whatever the store changed since. Its `reference` is the id
  of the refund's own row, so a job that runs twice gives the money back once. Call it outside a transaction.

  ## What goes wrong

  Every function answers `{:error, sentence}`, a text for the person who sees it, with nothing of the provider's
  in it. What the provider said is in telemetry, by the name of its error.

  ## Telemetry

    * `[:mishka_cms, :commerce_pay, :checkout | :capture | :refund, :start | :stop | :exception]`, spans with `%{site_id:, provider:,
      key_set:}`, and on `:stop` an `outcome:`, `:ok` or the name of the error;
    * `[:mishka_cms, :commerce_pay, :amount_mismatch]`, `%{count: 1}`, `%{site_id:, provider:, payment_id:}`: a
      payment is not the amount it was asked for. No amount is in it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Money, Settings}
  alias MishkaCommerce.Pay.{Connection, Payment, Tenant, Way, WayInfo}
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
    * `:cart_id`, `:attempt` - which cart, and how many times it was tried
    * `:total` - a `MishkaCommerce.Money`, what the buyer pays
    * `:lines` - `%{name:, quantity:, unit: Money}` each, shown on the provider's page (optional)
    * `:success_url`, `:cancel_url` - where the buyer comes back
    * `:delivery` - what the buyer chose, for a way that asks (`c:MishkaCommerce.Plugin.PayWay.fits?/2`)
    * `:email`, `:language`, `:expires_at`, `:customer_name` - when they are known

  It answers the `:url` to send the buyer to, the `:checkout_id`, the `:provider`, the `:key_set` and whether a
  person settles it (`:by_hand`).
  """
  @spec checkout(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def checkout(site_id, %{way: key, total: %Money{minor: minor}} = asked) when minor > 0 do
    case Enum.find(ways(site_id, sale(asked)), &(&1.key == key)) do
      nil -> {:error, gettext("This way to pay is not offered now. Pick another one.")}
      way -> open(way, site_id, asked)
    end
  end

  def checkout(_site_id, _asked), do: {:error, gettext("There is nothing to pay.")}

  defp sale(asked), do: %{total: asked.total, delivery: asked[:delivery]}

  defp open(way, site_id, asked) do
    attrs = way |> attrs(site_id, asked) |> Map.reject(fn {_name, value} -> value == nil end)

    with {:ok, opened} <- span(:checkout, way, site_id, fn -> MishkaPay.checkout(attrs) end) do
      {:ok,
       %{
         url: opened.url,
         checkout_id: opened.id,
         provider: way.provider,
         key_set: way.key_set,
         by_hand: way.by_hand
       }}
    end
  end

  defp attrs(way, site_id, asked) do
    %{
      provider: way.provider,
      tenant: Tenant.name(site_id, way.key_set),
      mode: :payment,
      items: items(asked),
      reference: "#{asked.cart_id}:#{asked.attempt}",
      metadata: %{
        "cart_id" => asked.cart_id,
        "site_id" => site_id,
        "key_set" => to_string(way.key_set)
      },
      success_url: asked.success_url,
      cancel_url: asked[:cancel_url],
      customer: customer(asked),
      locale: asked[:language],
      expires_at: asked[:expires_at],
      payment_methods: way.method && [way.method],
      capture: capture(way, site_id)
    }
  end

  # Held on the card until the order ships, where the store asked for it and the provider can.
  defp capture(way, site_id) do
    with true <- Settings.get("commerce.pay.capture_when_sent", site_id),
         {:ok, _provider} <- Provider.capable(way.provider, :capture) do
      :manual
    else
      _at_once -> nil
    end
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
  Reads a checkout again, for the page a buyer comes back to. `key_set` is what `checkout/2` answered. Whoever
  has its id may be anybody: compare its `:reference` with the cart of the visitor before showing a thing.
  """
  @spec fetch_checkout(String.t(), :test | :live, String.t(), String.t()) ::
          {:ok, MishkaPay.Checkout.t()} | {:error, String.t()}
  def fetch_checkout(site_id, key_set, provider, checkout_id) do
    provider
    |> MishkaPay.fetch_checkout(checkout_id, Tenant.name(site_id, key_set))
    |> worded()
  end

  @doc """
  Whether a payment is exactly what was asked for: paid, and the same amount in the same currency. An order
  whose payment is not has to be held for a person to look at.
  """
  @spec settles?(Payment.t(), Money.t()) :: boolean()
  def settles?(%Payment{status: :paid} = payment, %Money{} = asked) do
    case amount(payment) == asked do
      true ->
        true

      false ->
        meta = %{site_id: payment.site_id, provider: payment.provider, payment_id: payment.id}
        :telemetry.execute(@event ++ [:amount_mismatch], %{count: 1}, meta)
        false
    end
  end

  def settles?(%Payment{}, %Money{}), do: false

  @doc """
  Takes the money of a payment that is held on the card (`status: :authorized`), all of it. The row is written
  when the provider tells.
  """
  @spec capture(Payment.t()) :: {:ok, MishkaPay.Payment.t()} | {:error, String.t()}
  def capture(%Payment{} = payment) do
    span(:capture, payment, payment.site_id, fn ->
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

    span(:refund, payment, payment.site_id, fn -> MishkaPay.refund(attrs) end)
  end

  # Only a payment settled by hand says who gave the money back, and only a mishka_pay that has such
  # payments takes it.
  defp by_hand(%{provider: @by_hand}, opts),
    do: opts |> Keyword.take([:by, :note]) |> Map.new()

  defp by_hand(_payment, _opts), do: %{}

  defp span(name, %{provider: provider, key_set: key_set}, site_id, fun) do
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
