# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.Rates do
  @moduledoc """
  What a price of a store is in another currency: the one reader of the rates, for the shop's pages, the
  admin's example and a sum over stores.

      rates = Rates.of(site_id)
      Rates.codes(rates)                     #=> ["EUR", "JPY"]
      {:ok, price} = Rates.show(rates, price, "EUR")

  A store **charges** in one currency, its own (`MishkaCommerce.Store.StoreProfile`). What `show/3`
  answers is only for a visitor to read: no order, refund or payout is counted from it.

  ## Which rate

  A seller types a rate, one unit of the store's currency in the other (`MishkaCommerce.Store.ShownCurrency`).
  A plugin that knows rates (`MishkaCommerce.Plugin.Market`) gives them too: its rate is used while the
  setting `commerce.languages.provider_rates` is on, and the typed one waits. With the setting off the
  typed rate is used, and the plugin's where none is typed. A currency with no rate is not shown.

  A typed rate keeps the currency it was typed for, so after the store's own changes it is not used.

  ## Rounding

  `convert/3` rounds half up to the currency's smallest unit (`MishkaCommerce.Amount.round/1`). `show/3` then makes the
  price neat while `commerce.languages.round_shown` is on (`neat/1`). `convert/3` never does: a sum is
  converted with it.

  `of/1` costs two queries, for any number of prices after it.
  """

  use GuardedStruct

  alias MishkaCommerce.{Amount, Failure, Plugins, Settings}
  alias MishkaCommerce.Plugin.Market
  alias MishkaCommerce.Store.{ShownCurrency, StoreProfile}

  @round "commerce.languages.round_shown"
  @provider "commerce.languages.provider_rates"
  @most Decimal.new(1_000_000)
  @decimals 8

  guardedstruct do
    field :base, String.t(), enforce: true, doc: "The currency the store charges in."
    field :neat?, boolean(), default: true, doc: "Whether a shown price is made neat."

    field :rates, map(),
      default: %{},
      doc: "What one unit of `base` is in each currency a visitor may see prices in."
  end

  @typedoc "A rate, when it was set, and by whom: a person, or the plugin of this key."
  @type rate :: %{rate: Decimal.t(), at: DateTime.t() | nil, by: :typed | String.t()}

  @doc "The rates of the store `site_id`, or of the one whose profile was read already; `nil` for a site that is no store."
  @spec of(String.t() | StoreProfile.t() | nil) :: t() | nil
  def of(nil), do: nil

  def of(%StoreProfile{site_id: site_id, currency: base}),
    do: of(site_id, base, MishkaCommerce.shown_currencies!(tenant: site_id))

  def of(site_id),
    do: of(MishkaCommerce.public_store_profile!(tenant: site_id, not_found_error?: false))

  defp of(site_id, base, currencies) do
    given = given(base, site_id)

    rates =
      for %ShownCurrency{on: true, code: code} = currency <- currencies,
          code != base,
          %{rate: rate} <- [used(currency, base, given, site_id)],
          into: %{},
          do: {code, rate}

    struct!(__MODULE__, base: base, neat?: neat?(site_id), rates: rates)
  end

  @doc "The currencies a visitor may see prices in, beside the store's own."
  @spec codes(t()) :: [String.t()]
  def codes(%__MODULE__{rates: rates}), do: rates |> Map.keys() |> Enum.sort()

  @doc "The price as a visitor reads it in the currency `code`, or `:error` when it is not shown."
  @spec show(t(), Money.t(), String.t()) :: {:ok, Money.t()} | :error
  def show(%__MODULE__{base: base}, money, base), do: own(money, base)

  def show(%__MODULE__{neat?: neat?} = rates, money, code) do
    with {:ok, shown} <- convert(rates, money, code),
         do: {:ok, if(neat?, do: neat(shown), else: shown)}
  end

  @doc "`money` at the store's rate, rounded half up and not made neat, so that a sum of them stays right."
  @spec convert(t(), Money.t(), String.t()) :: {:ok, Money.t()} | :error
  def convert(%__MODULE__{base: base}, money, base), do: own(money, base)

  def convert(%__MODULE__{base: base, rates: rates}, money, code) do
    with {:ok, own} <- own(money, base),
         %{^code => rate} <- rates do
      {:ok, converted(own, rate, code)}
    else
      _not_shown -> :error
    end
  end

  defp own(%Money{currency: currency} = money, base),
    do: if(to_string(currency) == base, do: {:ok, money}, else: :error)

  defp converted(%{currency: base} = money, rate, code) do
    %{currency: to} = Amount.least(code)
    money |> Money.to_currency!(to, %{base => Decimal.new(1), to => rate}) |> Amount.round()
  end

  @doc """
  A shown price made neat: with decimals, up to the next whole unit less a hundredth of it; without, up to
  the next ten. Nothing stays nothing, and less than nothing is left as it is.

      $21.34 -> $21.99    ¥1,493 -> ¥1,500    $0.00 -> $0.00
  """
  @spec neat(Money.t()) :: Money.t()
  def neat(%Money{currency: currency, amount: amount} = money) do
    cond do
      not Money.positive?(money) -> money
      Amount.places(currency) == 0 -> Amount.of(currency, up(amount, -1))
      true -> Amount.of(currency, Decimal.sub(up(amount, 0), "0.01"))
    end
  end

  defp up(amount, places), do: Decimal.round(amount, places, :ceiling)

  @doc """
  Which of a typed rate and a plugin's (`given/2`) counts for a currency, by the setting
  `commerce.languages.provider_rates`; `nil` with neither.
  """
  @spec used(struct(), String.t(), %{String.t() => rate()}, String.t()) :: rate() | nil
  def used(%ShownCurrency{} = currency, base, given, site_id) do
    typed = typed(currency, base)
    plugin = given[currency.code]

    if Settings.get(@provider, site_id), do: plugin || typed, else: typed || plugin
  end

  defp typed(%{rate: %Decimal{} = rate, rate_from: base, rate_at: at}, base),
    do: %{rate: rate, at: at, by: :typed}

  defp typed(_none, _base), do: nil

  @doc "The store's switch `commerce.languages.round_shown`: whether a price is made neat for a visitor."
  @spec neat?(String.t()) :: boolean()
  def neat?(site_id), do: Settings.get(@round, site_id)

  @doc """
  What the store's plugins say one unit of `base` is in other currencies. The first plugin that knows a
  currency gives its rate. One that fails, or says what is no rate, is left out and written to the log.
  """
  @spec given(String.t(), String.t()) :: %{String.t() => rate()}
  def given(base, site_id) do
    Market
    |> Plugins.all(site_id)
    |> Enum.filter(&function_exported?(&1, :rates, 2))
    |> Enum.reduce(%{}, &Map.merge(told(&1, base, site_id), &2))
  end

  defp told(plugin, base, site_id) do
    for {code, %{rate: %Decimal{} = rate} = said} <- plugin.rates(base, site_id),
        rate?(rate),
        into: %{},
        do: {code, %{rate: rate, at: said[:at], by: plugin.__contract_values__().key}}
  catch
    kind, reason ->
      Failure.log("The rates of #{inspect(plugin)}", kind, reason, __STACKTRACE__)
      %{}
  end

  @doc "Whether a rate can be used: above nothing, and at most a million."
  @spec rate?(Decimal.t()) :: boolean()
  def rate?(%Decimal{coef: coef} = rate),
    do: is_integer(coef) and Decimal.positive?(rate) and not Decimal.gt?(rate, @most)

  @doc "The largest rate."
  @spec most() :: Decimal.t()
  def most, do: @most

  @doc "How many decimals a typed rate may have: enough for a yen in dollars, or a rial in euros."
  @spec decimals() :: pos_integer()
  def decimals, do: @decimals

  @doc "Whether `rate` is more than three times off the plugin's `given`, which a mistyped one is."
  @spec far?(Decimal.t(), Decimal.t()) :: boolean()
  def far?(rate, given) do
    Decimal.gt?(rate, Decimal.mult(given, 3)) or Decimal.lt?(Decimal.mult(rate, 3), given)
  end

  @doc "A price to show a rate with: 24 in a currency with decimals, 2400 in one without."
  @spec example(String.t()) :: Money.t()
  def example(currency) do
    Amount.of(currency, if(Amount.places(currency) == 0, do: 2_400, else: 24))
  end

  @doc """
  The example (`example/1`) in the currency `code`: the store's `price`, what it `comes_to` at the rate, and what a
  visitor is `shown`, which is the same while no price is made neat.
  """
  @spec worked(t(), String.t()) ::
          {:ok, %{price: Money.t(), comes_to: Money.t(), shown: Money.t()}} | :error
  def worked(%__MODULE__{base: base} = rates, code) do
    price = example(base)

    with {:ok, comes_to} <- convert(rates, price, code),
         {:ok, shown} <- show(rates, price, code),
         do: {:ok, %{price: price, comes_to: comes_to, shown: shown}}
  end
end
