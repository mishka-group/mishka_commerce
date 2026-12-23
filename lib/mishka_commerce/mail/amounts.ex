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
  alias MishkaCommerce.Money, as: Old
  alias MishkaCommerce.Orders.Helpers.Path

  @type of :: :items | :discount | :delivery | :tax | :credit | :total | :paid | :given_back

  @fields %{
    items: :items_minor,
    discount: :discount_minor,
    delivery: :delivery_minor,
    tax: :tax_minor,
    credit: :credit_minor,
    total: :total_minor,
    paid: :paid_minor,
    given_back: :refunded_minor
  }

  @doc "One amount of an order as its buyer writes it, nil when it is nothing."
  @spec said(struct(), of()) :: String.t() | nil
  def said(order, of), do: order |> Map.fetch!(@fields[of]) |> worded(order)

  @doc "What of the order is still to pay, nil when nothing is."
  @spec owed(struct()) :: String.t() | nil
  def owed(order), do: order |> Path.missing() |> worded(order)

  @doc "What a line costs."
  @spec line(struct(), struct()) :: String.t()
  def line(%{total_minor: minor}, order), do: worded(minor, order) || format(0, order)

  @doc "The total, also when it is nothing."
  @spec total(struct()) :: String.t()
  def total(%{total_minor: minor} = order), do: format(minor, order)

  @doc "Whether money of the order went back."
  @spec given_back?(struct()) :: boolean()
  def given_back?(%{refunded_minor: minor}), do: minor > 0

  @doc "What tells one refund of an order from the next: how much went back in all."
  @spec refund_mark(struct()) :: String.t()
  def refund_mark(%{refunded_minor: minor}), do: to_string(minor)

  @doc "Whether a line of store credit gave some."
  @spec added?(struct()) :: boolean()
  def added?(%{amount: amount}), do: Money.positive?(amount)

  @doc "The store credit a customer has now."
  @spec credit(struct()) :: String.t()
  def credit(customer), do: customer |> Buyers.credit() |> Amount.words()

  defp worded(0, _order), do: nil
  defp worded(minor, order), do: format(minor, order)

  defp format(minor, %{currency: currency}), do: minor |> Old.at(currency) |> Amount.words()
end
