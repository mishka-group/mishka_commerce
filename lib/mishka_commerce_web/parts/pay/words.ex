# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Pay.Words do
  @moduledoc "The words and the numbers the pages Payments, One provider and Tax share."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Money

  @fine 0.92

  @doc "A part between 0 and 1 as a percent, or \"n/a\" for nothing."
  @spec percent(float() | nil) :: String.t()
  def percent(nil), do: gettext("n/a")

  def percent(part) do
    part = Float.round(part, 3)
    digits = if part * 100 == round(part * 100), do: 0, else: 1
    Localized.number(part, format: :percent, fractional_digits: digits)
  end

  @doc "The colour of how often a payment goes through."
  @spec tone(float() | nil) :: :ok | :warn | :mute
  def tone(nil), do: :mute
  def tone(part) when part < @fine, do: :warn
  def tone(_part), do: :ok

  @doc "\"3 payments\"."
  @spec payments(non_neg_integer()) :: String.t()
  def payments(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} payment}}\n* {{{$count} payments}}",
      count: count
    )
  end

  @doc "Why payments failed, as the seller reads it."
  @spec reason(MishkaCommerce.Pay.Report.reason()) :: String.t()
  def reason(:declined), do: gettext("The bank declined the card")
  def reason(:bank_check), do: gettext("The check of the bank was not finished")
  def reason(:no_money), do: gettext("Not enough money")
  def reason(:another), do: gettext("Something else")

  @doc "Why a payment needs a person, and what each of the two answers does."
  @spec needs(atom()) :: String.t()
  def needs(:no_order), do: gettext("It arrived, and no order was made of it.")

  def needs(:superseded),
    do: gettext("The buyer changed the cart and then paid the older one.")

  def needs(:closed), do: gettext("It was paid after the checkout had ended.")
  def needs(:paid_twice), do: gettext("The buyer paid twice. The order has the other payment.")
  def needs(:order_ended), do: gettext("The order was cancelled before it came. Give it back.")
  def needs(:another_amount), do: gettext("The amount is not what the cart came to.")
  def needs(:another_currency), do: gettext("The currency is not the one of the cart.")
  def needs(:another_key_set), do: gettext("It was made in another mode than the checkout.")

  def needs(:another_provider),
    do: gettext("It came through another provider than the buyer picked.")

  def needs(:money_gone),
    do: gettext("The money of an order that was waiting is gone. Do not send the parcel.")

  def needs(_another), do: gettext("It is not of an order of this store.")

  @doc "The amount of a payment's row."
  @spec amount(%{:amount => Decimal.t(), :currency => String.t(), optional(atom()) => any()}) ::
          String.t()
  def amount(%{amount: amount, currency: currency}),
    do: currency |> Elixir.Money.new!(amount) |> Money.from_pay() |> Money.format()
end
