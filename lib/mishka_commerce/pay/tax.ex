# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Tax do
  @moduledoc """
  Works out the tax of a cart. Commerce knows no rate: it asks the store's tax service (`MishkaCommerce.Plugin.TaxService`),
  which is that of its payment provider unless a plugin brings another.

      case Tax.calculate(site_id, %{currency: "USD", address: address, lines: lines, delivery: delivery}) do
        {:ok, answer} -> keep(answer)
        {:off, _sentence} -> no_tax()
        {:error, sentence} -> stop_the_checkout(sentence)
      end

  The three answers are not the same, and a checkout must tell them apart:

    * `{:ok, answer}` - counted, a `MishkaCommerce.Pay.TaxAnswer`. It may be zero;
    * `{:off, sentence}` - the store has no tax service, so it collects none. The Tax page shows the sentence;
    * `{:error, sentence}` - it has one and it could not count. **The sale waits**: it never goes on with no
      tax, which the store would owe. A service that is on but broken is this answer too (`service/1`).

  Before the service is asked, the plugins of `commerce:tax:before_calculate` may change the lines or refuse.
  What they answer is checked again like a form's.

  A buyer marked "no tax" (`no_tax: true`) pays none while the store's switch says so. A delivery that is not
  taxed is not sent.

  ## An answer that is kept

  Hand the last answer in (`calculate/3`) and the same cart is not asked twice. It is used again only while
  everything it was decided by is the same: the store, the cart, the currency, the address, the lines and the delivery, the
  store's own tax switches, and what the service counts with (`c:MishkaCommerce.Plugin.TaxService.basis/1`: the
  account, its set of keys, the places it collects in). Whether the buyer pays no tax is decided anew each time,
  before a kept answer is looked at. No answer is good for longer than an hour, a free one for 15 minutes.

  `holds?/3` asks the same of the answer a checkout is opened with, all but the lines and the buyer: ask
  `calculate/3` once more, with the last answer, as the buyer presses the button.

  ## Telemetry

  `[:mishka_cms, :commerce_pay, :tax, :start | :stop | :exception]`, a span around the service, with
  `%{site_id:, service:}` and on `:stop` an `outcome:`, `:ok` or `:error`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Events, Failure, PluginRun, Plugins, Settings}
  alias MishkaCommerce.Pay.{Checkout, Connection, TaxAnswer, TaxRequest}
  alias MishkaCommerce.Plugin.TaxService
  alias MishkaPay.Provider

  @event [:mishka_cms, :commerce_pay, :tax]
  @switches ~w(commerce.tax.in_prices commerce.tax.on_delivery commerce.tax.free_for_marked)
  @kept_seconds 3600
  @free_seconds 900

  @doc """
  Counts the tax of a cart. `asked` has the `:cart_id`, the `:currency`, the `:address` the parcel goes to
  (`%{country:, postal_code:, state:, city:, line1:}`), the `:lines` (`%{reference:, amount: Money,
  quantity:, tax_code:}`), the `:delivery` (a `Money` or nil) and `:no_tax`. `last` is an answer for the cart
  as it was, or nil.
  """
  @spec calculate(String.t(), map(), TaxAnswer.t() | nil) ::
          {:ok, TaxAnswer.t()} | {:off, String.t()} | {:error, String.t()}
  def calculate(site_id, asked, last \\ nil) do
    with {:ok, service} <- service(site_id),
         {:ok, lines} <- lines(site_id, asked),
         {:ok, request} <- request(site_id, asked, lines) do
      basis = basis(site_id, service)
      hash = digest({request, asked.cart_id, basis})

      cond do
        free?(site_id, asked) -> request |> free(basis) |> of_cart(asked.cart_id)
        same?(last, request, hash) -> {:ok, last}
        true -> service |> count(request, basis, hash) |> of_cart(asked.cart_id)
      end
    else
      {:broken, _for_the_seller} -> {:error, not_now()}
      off_or_error -> off_or_error
    end
  end

  defp of_cart({:ok, answer}, cart_id), do: {:ok, %{answer | cart_id: cart_id}}
  defp of_cart({:error, sentence}, _cart_id), do: {:error, sentence}

  @doc """
  Whether `answer` may be used now for `sale`, the `%{cart_id:, currency:, key_set:}` of a checkout of the store. It
  may not when it is another store's, cart's or currency's, too old, counted with the other set of keys, or when the
  store's tax changed since: a switch, the account, a new place.
  """
  @spec holds?(TaxAnswer.t(), String.t(), %{
          cart_id: String.t(),
          currency: String.t(),
          key_set: :test | :live
        }) :: boolean()
  def holds?(%TaxAnswer{} = answer, site_id, %{
        cart_id: cart_id,
        currency: currency,
        key_set: keys
      }) do
    with true <- answer.site_id == site_id and answer.cart_id == cart_id,
         true <- answer.currency == currency and answer.key_set in [nil, keys],
         true <- fresh?(answer),
         {:ok, service} <- service(site_id) do
      answer.basis == basis(site_id, service)
    else
      _another -> false
    end
  end

  # What decides the tax beside the cart itself.
  defp basis(site_id, service) do
    own = if function_exported?(service, :basis, 1), do: service.basis(site_id)
    switches = Enum.map(@switches, &Settings.get(&1, site_id))
    digest({site_id, service.__contract_values__().key, switches, own})
  end

  defp digest(term) do
    :sha256
    |> :crypto.hash(:erlang.term_to_binary(term, [:deterministic]))
    |> Base.url_encode64(padding: false)
  end

  @doc """
  The store's tax service now: `{:ok, service}`; `{:off, sentence}` when it has none, so it collects no tax; or
  `{:broken, sentence}` when it has one that does not work, so nothing can be sold until it does. The sentence is for
  the seller. A broken one is never taken for none, and never passed over for the next one.
  """
  @spec service(String.t()) :: {:ok, module()} | {:off, String.t()} | {:broken, String.t()}
  def service(site_id) do
    TaxService
    |> Plugins.all(site_id)
    |> Enum.reduce_while({:off, none()}, fn service, _off ->
      case state(service, site_id) do
        :on -> {:halt, {:ok, service}}
        {:off, sentence} when is_binary(sentence) -> {:cont, {:off, sentence}}
        _broken -> {:halt, {:broken, broken(service)}}
      end
    end)
  end

  defp state(service, site_id) do
    service.state(site_id)
  catch
    kind, reason ->
      Failure.log("The tax service #{inspect(service)}", kind, reason, __STACKTRACE__)
      :failed
  end

  defp none, do: gettext("No tax service is on, so no tax is added to any order.")

  defp broken(service) do
    gettext(
      "{$service} is on but does not work, so nobody can pay. Repair it, or turn it off to sell with no tax.",
      service: service.info().label
    )
  end

  @doc "What a buyer reads while the store's tax cannot be worked out."
  @spec not_now() :: String.t()
  def not_now,
    do:
      gettext("The tax of your order cannot be worked out right now. Try again in a few minutes.")

  @doc """
  The payment provider whose tax service the store uses, and with which keys: the first one connected that has
  one. A store with PayPal or payments by hand alone has none.
  """
  @spec account(String.t()) ::
          {:ok, %{provider: String.t(), key_set: :test | :live}} | {:off, String.t()}
  def account(site_id) do
    connections = Ash.read!(Connection, tenant: site_id, authorize?: false)
    on = connections |> Enum.filter(&(&1.state == :on)) |> Enum.sort_by(& &1.id)

    case {Enum.find(on, &counts?/1), on} do
      {%{} = connection, _on} ->
        {:ok, %{provider: connection.provider, key_set: connection.mode}}

      {nil, []} ->
        {:off, gettext("Connect a payment provider that has a tax service first.")}

      {nil, on} ->
        {:off, gettext("{$providers} has no tax service.", providers: names(on))}
    end
  end

  defp counts?(%{provider: provider}), do: match?({:ok, _}, Provider.capable(provider, :tax))
  defp names(connections), do: Enum.map_join(connections, ", ", &Provider.label_of(&1.provider))

  defp lines(site_id, asked) do
    payload = %{lines: asked.lines, address: asked.address, currency: asked.currency}

    case PluginRun.ask(Events.tax_before_calculate(), payload, site_id) do
      {:ok, %{lines: lines}} -> {:ok, lines}
      {:refuse, sentence} -> {:error, sentence}
    end
  end

  defp request(site_id, asked, lines) do
    attrs = %{
      site_id: site_id,
      currency: asked.currency,
      in_prices: Settings.get("commerce.tax.in_prices", site_id),
      address: asked.address,
      lines: lines
    }

    with {:ok, request} <- attrs |> with_delivery(asked[:delivery], site_id) |> built(),
         true <- one_currency?(request) do
      {:ok, request}
    else
      _wrong -> {:error, gettext("The tax of this cart cannot be worked out.")}
    end
  end

  defp with_delivery(attrs, %{minor: minor} = delivery, site_id) when minor > 0 do
    case Settings.get("commerce.tax.on_delivery", site_id) do
      true -> Map.put(attrs, :delivery, delivery)
      _not_taxed -> attrs
    end
  end

  defp with_delivery(attrs, _nothing, _site_id), do: attrs

  defp built(attrs), do: TaxRequest.builder(attrs)

  defp one_currency?(%{currency: currency, lines: lines, delivery: delivery}) do
    lines
    |> Enum.map(& &1.amount.currency)
    |> Kernel.++(if(delivery, do: [delivery.currency], else: []))
    |> Enum.all?(&(&1 == currency))
  end

  defp same?(%TaxAnswer{free: false, hash: hash} = last, request, hash) do
    fresh?(last) and last.site_id == request.site_id and last.currency == request.currency
  end

  defp same?(_none_or_another, _request, _hash), do: false

  defp fresh?(%{expires_at: %DateTime{} = until}), do: DateTime.after?(until, DateTime.utc_now())
  defp fresh?(_endless), do: false

  defp until(seconds, said \\ nil) do
    ours = DateTime.add(DateTime.utc_now(), seconds)
    if said && DateTime.before?(said, ours), do: said, else: ours
  end

  defp free?(site_id, asked),
    do: asked[:no_tax] == true and Settings.get("commerce.tax.free_for_marked", site_id) == true

  defp free(request, basis) do
    TaxAnswer.builder(%{
      site_id: request.site_id,
      currency: request.currency,
      in_prices: request.in_prices,
      tax_minor: 0,
      free: true,
      basis: basis,
      expires_at: until(@free_seconds)
    })
  end

  defp count(service, request, basis, hash) do
    meta = %{site_id: request.site_id, service: service.__contract_values__().key}

    :telemetry.span(@event, meta, fn ->
      answer = service |> counted(request) |> checked(request) |> kept(service, basis, hash)
      {answer, Map.put(meta, :outcome, elem(answer, 0))}
    end)
  end

  defp counted(service, request) do
    service.calculate(request)
  catch
    kind, reason ->
      Failure.log("The tax service #{inspect(service)}", kind, reason, __STACKTRACE__)
      :failed
  end

  # Another package's answer: of this store, in this currency, and no tax below zero.
  defp checked({:ok, %TaxAnswer{} = answer}, request) do
    ours? = answer.site_id == request.site_id and answer.currency == request.currency
    amounts = [answer.tax_minor, answer.delivery_minor | Enum.map(answer.lines, & &1.tax_minor)]

    case ours? and Enum.all?(amounts, &(is_integer(&1) and &1 >= 0)) do
      true -> {:ok, answer}
      false -> {:error, failed()}
    end
  end

  defp checked({:error, sentence}, _request) when is_binary(sentence),
    do: {:error, sentence}

  defp checked(_wrong, _request), do: {:error, failed()}

  # A store that changed its keys or a place while the service counted has an answer to something else.
  defp kept({:ok, %{site_id: site_id} = answer}, service, basis, hash) do
    case basis(site_id, service) do
      ^basis ->
        until = until(@kept_seconds, answer.expires_at)
        {:ok, %{answer | free: false, basis: basis, hash: hash, expires_at: until}}

      _changed ->
        {:error, failed()}
    end
  end

  defp kept({:error, sentence}, _service, _basis, _hash), do: {:error, sentence}

  defp failed, do: gettext("The tax service did not answer. Try again in a minute.")

  @doc """
  Tells the service of a sale that is settled, for its reports, by the id of its order. The answer has to be of the
  checkout's own store, cart, currency and set of keys, so nothing paid for a test is in the live reports. An answer
  nobody counted (a buyer who pays no tax) has nothing to tell. The service that counted is told even when the store
  turned it off since.
  """
  @spec record(TaxAnswer.t(), Checkout.t()) :: :ok | {:error, String.t()}
  def record(%TaxAnswer{site_id: id, currency: currency} = answer, %Checkout{} = checkout)
      when id == checkout.site_id and currency == checkout.currency and
             answer.cart_id == checkout.cart_id and
             checkout.state == :settled and answer.key_set in [nil, checkout.key_set],
      do: told(answer, checkout.order_id)

  def record(%TaxAnswer{}, %Checkout{}),
    do: {:error, gettext("This tax is not of this sale.")}

  defp told(%{service: nil}, _order_id), do: :ok

  defp told(%{service: key} = answer, order_id) do
    services = Plugins.installed(TaxService)

    case Enum.find(services, &(&1.__contract_values__().key == key)) do
      nil -> {:error, none()}
      service -> service.record(answer, order_id)
    end
  end
end
