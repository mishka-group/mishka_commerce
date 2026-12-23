# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Price do
  @moduledoc """
  The one place a price of the shop is worked out and put in words: on a card, on the page of a product, in a feed and in
  what a search engine reads. No template counts, rounds or compares.

      Price.of(visitor, variants, tax_kind)
      #=> %Price{now: "$24.00", from?: true, before: nil, tax: :included, ...}

  With several prices it is the lowest, and `from?` is true. `before` is the price the same variant had before, for a sale,
  and only while it is the higher one. A visitor who reads another currency gets `now` in it and `charged`, what they pay
  in the store's own.

  `tax` is `:included`, `:added` (at the checkout) or nil for what is not taxed, as `commerce.tax.in_prices` says.
  `MishkaCommerce.Storefront.Words` says it.
  """

  use GuardedStruct

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Money
  alias MishkaCommerce.Store.Helpers.Rates
  alias MishkaCommerce.Storefront.Visitor

  guardedstruct do
    field :now, String.t(), enforce: true, doc: "The price as the visitor reads it."
    field :before, String.t(), doc: "The price before a sale."
    field :percent_off, integer(), default: 0
    field :off, String.t(), doc: "The same as the visitor reads it, `-25%`, nil without a sale."
    field :from?, boolean(), default: false, doc: "Whether another variant costs more."
    field :up_to, String.t(), doc: "The highest price, when it is not the only one."
    field :tax, atom()
    field :charged, String.t(), doc: "What is paid, when the visitor reads another currency."
    field :amount, struct(), enforce: true, doc: "The lowest price in the store's currency."
    field :was, struct(), doc: "The price before a sale, in the store's currency."
    field :most, struct(), enforce: true, doc: "The highest."
  end

  @doc "The price of these variants of one product, or nil when none has one."
  @spec of(Visitor.t(), [map()], String.t()) :: t() | nil
  def of(%Visitor{} = visitor, variants, tax_kind) do
    case Enum.filter(variants, &is_integer(&1.price_minor)) do
      [] -> nil
      priced -> worked_out(visitor, priced, tax_kind)
    end
  end

  defp worked_out(visitor, priced, tax_kind) do
    {lowest, highest} = Enum.min_max_by(priced, & &1.price_minor)
    amount = money(lowest.price_minor, visitor)
    most = money(highest.price_minor, visitor)
    before = before(lowest, visitor)
    several? = most.minor > amount.minor
    percent_off = percent_off(before, amount)

    struct!(__MODULE__,
      now: shown(visitor, amount),
      before: before && shown(visitor, before),
      percent_off: percent_off,
      off: off(percent_off),
      from?: several?,
      up_to: if(several?, do: shown(visitor, most)),
      tax: tax(visitor, tax_kind),
      charged: charged(visitor, amount),
      amount: amount,
      was: before,
      most: most
    )
  end

  defp money(minor, %{charged: currency}), do: struct!(Money, minor: minor, currency: currency)

  defp before(%{price_minor: now, compare_at_minor: before}, visitor)
       when is_integer(before) and before > now,
       do: money(before, visitor)

  defp before(_no_sale, _visitor), do: nil

  defp percent_off(nil, _now), do: 0

  defp percent_off(%{minor: before}, %{minor: now}), do: div((before - now) * 100, before)

  defp off(0), do: nil
  defp off(percent), do: Localized.number(-percent / 100, format: :percent)

  defp shown(%{rates: rates, currency: currency}, money) do
    case Rates.show(rates, money, currency) do
      {:ok, shown} -> Money.format(shown)
      :error -> Money.format(money)
    end
  end

  defp charged(%{currency: same, charged: same}, _amount), do: nil
  defp charged(_visitor, amount), do: Money.format(amount)

  defp tax(_visitor, "none"), do: nil
  defp tax(%{tax_in?: true}, _kind), do: :included
  defp tax(_visitor, _kind), do: :added

  @doc """
  What a visitor typed as a limit of the price, in the smallest unit of the store's currency; nil for what is no amount. A
  limit in another currency is turned back at the store's rate, `:least` down and `:most` up, so no product they mean is lost.
  """
  @spec limit(Visitor.t(), term(), :least | :most) :: non_neg_integer() | nil
  def limit(%Visitor{} = visitor, typed, which) when is_binary(typed) and typed != "" do
    case Money.parse(String.slice(typed, 0, 20), visitor.currency) do
      {:ok, minor} -> minor |> back(visitor, which) |> min(2_000_000_000)
      {:error, _unreadable} -> nil
    end
  end

  def limit(_visitor, _nothing, _which), do: nil

  defp back(minor, %{currency: same, charged: same}, _which), do: minor

  defp back(minor, %{currency: currency, charged: charged, rates: rates}, which) do
    Money
    |> struct!(minor: minor, currency: currency)
    |> Money.amount()
    |> Decimal.div(rates.rates[currency])
    |> Decimal.mult(Integer.pow(10, Money.digits(charged)))
    |> Decimal.round(0, if(which == :least, do: :floor, else: :ceiling))
    |> Decimal.to_integer()
  end
end
