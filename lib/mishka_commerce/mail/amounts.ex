# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Amounts do
  @moduledoc """
  The amounts of an order in the words of an email, and the only file of the emails that reads one. It answers text for a reader
  (`MishkaCommerce.Amount.words/1` in the language that is spoken) and whether there is anything to say, never a number an email
  would count with.
  """

  alias MishkaCommerce.{Amount, Buyers}
  alias MishkaCommerce.Orders.Helpers.Path

  @type of :: :items | :discount | :delivery | :tax | :credit | :total | :paid | :given_back

  @fields %{
    items: :items,
    discount: :discount,
    delivery: :delivery_price,
    tax: :tax_total,
    credit: :credit,
    total: :total,
    paid: :paid,
    given_back: :refunded
  }

  @doc "One amount of an order as its buyer writes it, nil when it is nothing."
  @spec said(struct(), of()) :: String.t() | nil
  def said(order, of), do: order |> Map.fetch!(@fields[of]) |> worded()

  @doc "What of the order is still to pay, nil when nothing is."
  @spec owed(struct()) :: String.t() | nil
  def owed(order), do: order |> Path.missing() |> worded()

  @doc "What a line costs before the discount, which has a row of its own under the lines, as in the cart."
  @spec line(struct()) :: String.t()
  def line(%{total: total, discount: discount}),
    do: total |> Money.add!(discount) |> Amount.words()

  @doc "The total, also when it is nothing."
  @spec total(struct()) :: String.t()
  def total(%{total: total}), do: Amount.words(total)

  @doc "Whether money of the order went back."
  @spec given_back?(struct()) :: boolean()
  def given_back?(%{refunded: refunded}), do: Money.positive?(refunded)

  @doc "What tells one refund of an order from the next: how much went back in all."
  @spec refund_mark(struct()) :: String.t()
  def refund_mark(%{refunded: refunded}), do: Amount.plain(refunded)

  @doc "Whether a line of store credit gave some."
  @spec added?(struct()) :: boolean()
  def added?(%{amount: amount}), do: Money.positive?(amount)

  @doc "The store credit a customer has now."
  @spec credit(struct()) :: String.t()
  def credit(customer), do: customer |> Buyers.credit() |> Amount.words()

  defp worded(amount), do: if(Money.zero?(amount), do: nil, else: Amount.words(amount))
end
