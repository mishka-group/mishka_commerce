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
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Delivery.{Request, ShippingRate}
  alias MishkaCommerce.{Failure, Money, Plugins}
  alias MishkaCommerce.Helpers.{Secret, Shapes}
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

  @doc "The most an amount may be, in the smallest unit: a price, the price of a kilogram or an amount of a cart."
  @spec most(:price | :per_kg | :cart, String.t()) :: pos_integer()
  def most(what, currency), do: Map.fetch!(@most, what) * Integer.pow(10, Money.digits(currency))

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

  @doc "What a built-in rate costs for the cart of the request."
  @spec price(ShippingRate.t(), Request.t()) :: non_neg_integer()
  def price(%{free_from_minor: free}, %{subtotal_minor: cart}) when free > 0 and cart >= free,
    do: 0

  def price(%{kind: "standard"} = rate, %{weight_grams: grams}),
    do: rate.price_minor + rate.per_kg_minor * max(0, ceil(grams / 1000) - 1)

  def price(%{kind: "by_total", steps: steps, price_minor: price}, %{subtotal_minor: cart}) do
    steps
    |> steps()
    |> Enum.reduce(price, fn
      {from, step}, _below when cart >= from -> step
      _not_reached, below -> below
    end)
  end

  @doc "The steps of a rate, `{from which cart on, price}`, as they were typed or as they were read back."
  @spec steps([map()]) :: [{term(), term()}]
  def steps(steps) do
    Enum.map(steps, fn step ->
      step = Shapes.to_data(step)
      {step["from_minor"], step["price_minor"]}
    end)
  end

  @doc """
  The price of a rate in words, in the reader's language: "$24.00 + $6.00 for each kg after the first, free from
  $80.00". The unit is the store's: a store that weighs in pounds reads the same kilogram as 2.2 lb.
  """
  @spec words(ShippingRate.t(), :metric | :imperial) :: String.t()
  def words(%{kind: "standard"} = rate, unit) do
    price = amount(rate.price_minor, rate.currency)

    case rate do
      %{per_kg_minor: 0} ->
        with_free(price, rate)

      %{per_kg_minor: more} ->
        more = amount(more, rate.currency)
        with_free(heavier(unit, price, more), rate)
    end
  end

  def words(%{kind: "by_total", steps: steps} = rate, _unit) do
    prices = [rate.price_minor | Enum.map(steps(steps), &elem(&1, 1))]

    with_free(
      gettext("{$least} to {$most}, by what the cart comes to",
        least: prices |> Enum.min() |> amount(rate.currency),
        most: prices |> Enum.max() |> amount(rate.currency)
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

  defp with_free(words, %{free_from_minor: 0}), do: words
  defp with_free(words, %{price_minor: 0, per_kg_minor: 0, kind: "standard"}), do: words

  defp with_free(words, %{free_from_minor: free, currency: currency}),
    do: gettext("{$price}, free from {$amount}", price: words, amount: amount(free, currency))

  @doc "An amount as a buyer reads it: `Free` for nothing."
  @spec amount(non_neg_integer(), String.t()) :: String.t()
  def amount(0, _currency), do: gettext("Free")

  def amount(minor, currency) do
    {:ok, money} = Money.new(minor, currency)
    Money.format(money)
  end
end
