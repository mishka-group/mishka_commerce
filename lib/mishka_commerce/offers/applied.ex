# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Applied do
  @moduledoc """
  What a cart costs with its discounts (`MishkaCommerce.Offers.Apply.apply/2`), before tax. `parts` are the
  discounts that count, the automatic one first; `lines` is what comes off each line in all, so the
  parts of `applied.lines` add up to `applied.off`, to the last yen.

  `why_not` says why a typed code does not count. Its `sentence` is for the buyer, `told_staff` for a person
  who may see the discount.

  An attempt to pay keeps it as plain data until its order is placed (`MishkaCommerce.Carts.Snapshot`), and `builder/1`
  reads that back as the same answer.
  """

  use GuardedStruct

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Offers.Cart

  guardedstruct do
    field :currency, String.t(), enforce: true
    field :items, Money.t(), enforce: true, validator: {MishkaPay.Money, :field}
    field :off, Money.t(), enforce: true, validator: {MishkaPay.Money, :field}

    dynamic_field :lines,
      validator: {__MODULE__, :by_line},
      doc: "Off each line in all, by its id."

    field :delivery, Money.t(),
      validator: {MishkaPay.Money, :field},
      doc: "What is left to pay for it, nil while unknown."

    field :delivery_off, Money.t(), enforce: true, validator: {MishkaPay.Money, :field}
    field :total, Money.t(), enforce: true, validator: {MishkaPay.Money, :field}

    sub_field :parts, list(struct()),
      structs: true,
      default: [],
      doc: "One discount that counts for the cart, and what it takes off." do
      field :discount_id, String.t(), enforce: true
      field :code_id, String.t()
      field :name, String.t(), enforce: true
      field :kind, String.t(), enforce: true
      field :automatic, boolean(), default: false

      field :amount, Money.t(),
        enforce: true,
        validator: {MishkaPay.Money, :field},
        doc: "Off the items: the sum of `lines`."

      field :delivery, Money.t(),
        enforce: true,
        validator: {MishkaPay.Money, :field},
        doc: "Off the delivery."

      dynamic_field :lines,
        validator: {MishkaCommerce.Offers.Applied, :by_line},
        doc: "Off each line, by its id."

      field :fixed, Money.t(),
        validator: {MishkaPay.Money, :field},
        doc: "What a plugin of `before_apply` made of the amount."
    end

    field :why_not, struct()

    field :code_id, String.t(),
      doc: "The typed code by its id, for the cart to keep, once it is said to be one."

    field :cart, struct(), struct: Cart, doc: "The cart this is the price of."

    dynamic_field :plain,
      validator: {__MODULE__, :plain},
      doc: "The same discounts before a plugin changed an amount."
  end

  @doc false
  def by_line(field, %{} = lines) when not is_struct(lines) do
    lines = Map.new(lines, fn {id, amount} -> {to_string(id), Amount.held(amount)} end)

    if Enum.all?(lines, fn {_id, amount} -> is_struct(amount, Money) end),
      do: {:ok, field, lines},
      else: {:error, field, "each line has an amount"}
  end

  def by_line(field, nil), do: {:ok, field, %{}}
  def by_line(field, _no_lines), do: {:error, field, "each line has an amount"}

  @doc false
  def plain(field, kept) when kept == %{}, do: {:ok, field, nil}

  def plain(field, %{} = kept) when not is_struct(kept) do
    with {:ok, applied} <- builder(kept), do: {:ok, field, applied}
  end

  def plain(field, value), do: {:ok, field, value}
end
