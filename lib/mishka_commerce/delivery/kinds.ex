# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Kinds do
  @moduledoc """
  How the price of a rate is worked out: the built-in kinds and the plugins' (`MishkaCommerce.Plugin.Rate`).

    * `standard`: one price, more for each kilogram after the first when the seller says so;
    * `by_total`: the price, and another one from each amount of the cart in `steps`.

  Both can be free from an amount of the cart. A started kilogram counts as a whole one. A plugin's kind is asked by
  `MishkaCommerce.Delivery.Rates` alone.

  A rate that goes by the weight has no price for a cart with a product that has none: `:no_weight`, unless the cart is large
  enough to go free. One price for every parcel needs no weight.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Amount, Failure, Plugins}
  alias MishkaCommerce.Delivery.{Request, ShippingRate}
  alias MishkaCommerce.Helpers.{Secret, Shapes, Worth}
  alias MishkaCommerce.Plugin.Rate

  @built_in ["standard", "by_total"]
  @most %{price: 99_999, per_kg: 9_999, cart: 999_999}

  @doc "Commerce's own, on in every store. Those of plugins come after them in a list."
  @spec built_in() :: [String.t()]
  def built_in, do: @built_in

  @doc "The kinds a rate of the store may be of, to pick from: its name and its key."
  @spec choices(String.t() | nil) :: [{String.t(), String.t()}]
  def choices(site_id) do
    [
      {gettext("One price, more for a heavy parcel"), "standard"},
      {gettext("By what the cart comes to"), "by_total"}
      | site_id |> infos() |> Enum.map(&{said(&1.label), &1.key})
    ]
  end

  defp infos(nil), do: []
  defp infos(site_id), do: Plugins.infos(Rate, site_id)

  defp said(words), do: Gettext.gettext(MishkaCmsCore.Gettext, words)

  @doc """
  The most an amount may be: a `:price`, the price of a kilogram (`:per_kg`) or an amount of a `:cart`. It catches a slip of the
  hand, so it goes by what the currency is worth (`MishkaCommerce.Helpers.Worth`): $99,999 for a price, and a million times
  that in rial.
  """
  @spec most(:price | :per_kg | :cart, String.t()) :: Money.t()
  def most(what, currency),
    do: Amount.of(currency, Map.fetch!(@most, what) * Worth.scale(currency))

  @doc "Whether an amount is more than `most/2`. One in another currency is for `OfStore` to refuse."
  @spec beyond?(Money.t() | nil, :price | :per_kg | :cart, String.t() | nil) :: boolean()
  def beyond?(%Money{currency: own} = amount, what, currency),
    do: to_string(own) == currency and Amount.compare(amount, most(what, currency)) == :gt

  def beyond?(_none, _what, _currency), do: false

  @doc "The struct a plugin's kind keeps its fields in, nil for a built-in one and for one that is off."
  @spec fields(String.t(), String.t()) :: module() | nil
  def fields(kind, site_id) do
    case section(kind, site_id) do
      {:ok, fields} -> fields
      _off -> nil
    end
  end

  defp section(kind, _site_id) when kind in @built_in, do: {:ok, nil}

  defp section(kind, site_id) do
    with {:ok, plugin} <- Plugins.fetch(Rate, kind, site_id),
         do: Failure.guarded(plugin, :fields, [])
  end

  @doc "What a seller filled in for a plugin's kind, checked by its own struct, as a plain map to keep."
  @spec cast(String.t(), map(), String.t()) :: {:ok, map()} | {:error, String.t()}
  def cast(kind, data, site_id) do
    case section(kind, site_id) do
      {:ok, nil} -> {:ok, %{}}
      {:ok, fields} -> fields |> asks_secret?() |> kept(fields, data)
      :error -> {:error, dgettext_noop("errors", "needs a kind this store has on")}
    end
  end

  defp asks_secret?(fields), do: Secret.names(fields) != []

  defp kept(true, _fields, _data),
    do: {:error, dgettext_noop("errors", "cannot hold a key or a password")}

  defp kept(false, fields, data) do
    case fields.builder(data || %{}) do
      {:ok, struct} -> {:ok, Shapes.to_data(struct)}
      {:error, _errors} -> {:error, dgettext_noop("errors", "is not what this kind asks for")}
    end
  end

  @doc "What a built-in rate costs for the cart of the request, or `:no_weight` when that is not known."
  @spec price(ShippingRate.t(), Request.t()) :: Money.t() | :no_weight
  def price(%{free_from: free} = rate, %{subtotal: cart} = request) do
    if Money.positive?(free) and reached?(cart, free),
      do: Money.zero(rate.currency),
      else: asked(rate, request)
  end

  defp asked(%{kind: "standard", per_kg: more, price: price} = rate, %{weight_grams: grams}) do
    cond do
      not by_weight?(rate) -> price
      is_nil(grams) -> :no_weight
      true -> Money.add!(price, Money.mult!(more, max(0, ceil(grams / 1000) - 1)))
    end
  end

  defp asked(%{kind: "by_total", steps: steps, price: price}, %{subtotal: cart}) do
    steps
    |> steps()
    |> Enum.reduce(price, fn {from, step}, below ->
      if reached?(cart, from), do: step, else: below
    end)
  end

  defp reached?(cart, from), do: Amount.compare(cart, from) != :lt

  @doc "Whether the price goes by the weight of the parcel, so every product needs one."
  @spec by_weight?(map()) :: boolean()
  def by_weight?(%{kind: "standard", per_kg: more}), do: Money.positive?(more)
  def by_weight?(_rate), do: false

  @doc "The steps of a rate, `{from which cart on, price}`, as they were typed or as they were read back. nil for what is no amount."
  @spec steps([map()]) :: [{Money.t() | nil, Money.t() | nil}]
  def steps(steps) do
    Enum.map(steps, fn step ->
      step = Shapes.to_data(step)
      {Amount.held(step["from"]), Amount.held(step["price"])}
    end)
  end

  @doc """
  The lowest price of the built-in rates among `rates`, for a light parcel and before free delivery: the `price`, the cart it is
  for (`from`, nothing for any), and what the smallest cart pays at least (`small`). nil when there is none.
  """
  @spec cheapest([ShippingRate.t()]) ::
          %{price: Money.t(), from: Money.t(), small: Money.t()} | nil
  def cheapest(rates) do
    case Enum.filter(rates, &(&1.kind in @built_in)) do
      [] ->
        nil

      rates ->
        {price, from} =
          rates
          |> Enum.flat_map(&prices/1)
          |> Enum.sort_by(&elem(&1, 1), Amount)
          |> Enum.min_by(&elem(&1, 0), Amount)

        %{price: price, from: from, small: rates |> Enum.map(& &1.price) |> Enum.min(Amount)}
    end
  end

  defp prices(%{kind: "by_total", steps: steps, free_from: free} = rate) do
    reached =
      for {from, step} <- steps(steps),
          Money.zero?(free) or not reached?(from, free),
          do: {step, from}

    [alone(rate) | reached]
  end

  defp prices(rate), do: [alone(rate)]

  defp alone(%{price: price, currency: currency}), do: {price, Money.zero(currency)}

  @doc "From which cart on a rate is free, by its own rule or by a step that costs nothing. nil for never."
  @spec free_from(ShippingRate.t()) :: Money.t() | nil
  def free_from(%{kind: kind, steps: steps, free_from: free}) do
    by_step =
      if kind == "by_total",
        do: for({from, price} <- steps(steps), Money.zero?(price), do: from),
        else: []

    Enum.min(if(Money.positive?(free), do: [free | by_step], else: by_step), Amount, fn -> nil end)
  end

  @doc """
  The price of a rate in words, in the reader's language: "$24.00 + $6.00 for each kg after the first, free from
  $80.00". The unit is the store's: a store that weighs in pounds reads the same kilogram as 2.2 lb.
  """
  @spec words(ShippingRate.t(), :metric | :imperial) :: String.t()
  def words(%{kind: "standard", price: price} = rate, unit) do
    if by_weight?(rate),
      do: with_free(heavier(unit, amount(price), amount(rate.per_kg)), rate),
      else: with_free(amount(price), rate)
  end

  def words(%{kind: "by_total", steps: steps, price: price} = rate, _unit) do
    prices = [price | steps |> steps() |> Enum.map(&elem(&1, 1))]

    with_free(
      gettext("{$least} to {$most}, by what the cart comes to",
        least: prices |> Enum.min(Amount) |> amount(),
        most: prices |> Enum.max(Amount) |> amount()
      ),
      rate
    )
  end

  def words(%{kind: kind, site_id: site_id, data: data, currency: currency}, _unit) do
    with {:ok, plugin} <- Plugins.fetch(Rate, kind, site_id),
         {:ok, words} when is_binary(words) <- Failure.guarded(plugin, :words, [data, currency]) do
      words
    else
      _off_or_failed -> gettext("No price: its plugin is off")
    end
  end

  defp heavier(:imperial, price, more) do
    gettext("{$price} + {$more} for each 2.2 lb after the first 2.2 lb", price: price, more: more)
  end

  defp heavier(_metric, price, more),
    do: gettext("{$price} + {$more} for each kg after the first", price: price, more: more)

  defp with_free(words, %{free_from: free} = rate) do
    if Money.zero?(free) or always_free?(rate),
      do: words,
      else: gettext("{$price}, free from {$amount}", price: words, amount: amount(free))
  end

  defp always_free?(%{kind: "standard", price: price} = rate),
    do: Money.zero?(price) and not by_weight?(rate)

  defp always_free?(_by_total), do: false

  @doc "An amount as a buyer reads it: `Free` for nothing."
  @spec amount(Money.t()) :: String.t()
  def amount(%Money{} = amount),
    do: if(Money.zero?(amount), do: gettext("Free"), else: Amount.words(amount))
end
