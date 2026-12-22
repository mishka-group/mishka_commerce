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
      tax, which the store would owe.

  Before the service is asked, the plugins of `commerce:tax:before_calculate` may change the lines or refuse.
  What they answer is checked again like a form's.

  A buyer marked "no tax" (`no_tax: true`) pays none while the store's switch says so. A delivery that is not
  taxed is not sent.

  Hand the last answer in (`calculate/3`) and the same cart is not asked twice: the service counts once for each
  thing it is asked.

  ## Telemetry

  `[:mishka_cms, :commerce_pay, :tax, :start | :stop | :exception]`, a span around the service, with
  `%{site_id:, service:}` and on `:stop` an `outcome:`, `:ok` or `:error`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Events, Failure, PluginRun, Plugins, Settings}
  alias MishkaCommerce.Pay.{Connection, TaxAnswer, TaxRequest}
  alias MishkaCommerce.Plugin.TaxService
  alias MishkaPay.Provider

  @event [:mishka_cms, :commerce_pay, :tax]

  @doc """
  Counts the tax of a cart. `asked` has the `:currency`, the `:address` the parcel goes to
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
      hash = hash(request, service, asked[:no_tax])

      cond do
        same?(last, hash) -> {:ok, last}
        free?(site_id, asked) -> free(request, hash)
        true -> count(service, request, hash)
      end
    end
  end

  @doc "The store's tax service now, or why it has none."
  @spec service(String.t()) :: {:ok, module()} | {:off, String.t()}
  def service(site_id) do
    TaxService
    |> Plugins.all(site_id)
    |> Enum.reduce_while({:off, none()}, fn service, off ->
      case state(service, site_id) do
        :on -> {:halt, {:ok, service}}
        {:off, sentence} when is_binary(sentence) -> {:cont, {:off, sentence}}
        _broken -> {:cont, off}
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

  defp hash(request, service, no_tax) do
    asked = :erlang.term_to_binary({request, service, no_tax == true}, [:deterministic])
    :sha256 |> :crypto.hash(asked) |> Base.url_encode64(padding: false)
  end

  defp same?(%TaxAnswer{hash: hash, expires_at: nil}, hash), do: true

  defp same?(%TaxAnswer{hash: hash, expires_at: until}, hash),
    do: DateTime.after?(until, DateTime.utc_now())

  defp same?(_none_or_another, _hash), do: false

  defp free?(site_id, asked),
    do: asked[:no_tax] == true and Settings.get("commerce.tax.free_for_marked", site_id) == true

  defp free(request, hash) do
    TaxAnswer.builder(%{
      site_id: request.site_id,
      currency: request.currency,
      in_prices: request.in_prices,
      tax_minor: 0,
      free: true,
      hash: hash
    })
  end

  defp count(service, request, hash) do
    meta = %{site_id: request.site_id, service: service.__contract_values__().key}

    :telemetry.span(@event, meta, fn ->
      answer = service |> counted(request) |> checked(request, hash)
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
  defp checked({:ok, %TaxAnswer{} = answer}, request, hash) do
    ours? = answer.site_id == request.site_id and answer.currency == request.currency
    amounts = [answer.tax_minor, answer.delivery_minor | Enum.map(answer.lines, & &1.tax_minor)]

    case ours? and Enum.all?(amounts, &(is_integer(&1) and &1 >= 0)) do
      true -> {:ok, %{answer | hash: hash}}
      false -> {:error, failed()}
    end
  end

  defp checked({:error, sentence}, _request, _hash) when is_binary(sentence),
    do: {:error, sentence}

  defp checked(_wrong, _request, _hash), do: {:error, failed()}

  defp failed, do: gettext("The tax service did not answer. Try again in a minute.")

  @doc """
  Tells the service of a paid sale, for its reports. `reference` is the order's id. An answer nobody counted (a
  buyer who pays no tax) has nothing to tell, and one counted with test keys goes to the test account.
  """
  @spec record(TaxAnswer.t(), String.t()) :: :ok | {:error, String.t()}
  def record(%TaxAnswer{service: nil}, _reference), do: :ok

  def record(%TaxAnswer{service: key, site_id: site_id} = answer, reference) do
    case Plugins.fetch(TaxService, key, site_id) do
      {:ok, service} -> service.record(answer, reference)
      :error -> {:error, none()}
    end
  end
end
