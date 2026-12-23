# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.TaxTold do
  @moduledoc """
  Tells the service that counted the tax of an order of the sale (`MishkaCommerce.Pay.Tax.record/2`), once the order is paid in full.
  The job of the payment does it, and comes again while the service does not answer. `tax_told_at` says it is done.
  """

  require Ash.Query

  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Money, as: Old
  alias MishkaCommerce.Orders.OrderLine
  alias MishkaCommerce.Pay.{Checkout, Tax, TaxAnswer}

  @doc "Tells the service, unless it knows, nobody counted the tax, or the order is not paid."
  @spec tell(struct()) :: {:ok, struct()} | {:error, term()}
  def tell(%{tax_told_at: nil, payment_state: :paid, tax: %{} = tax, site_id: site_id} = order) do
    with "" <> _ <- Shapes.at(tax, :service),
         %Checkout{} = checkout <- attempt(order),
         :ok <- Tax.record(answer(order, tax, checkout), checkout) do
      Ash.update(order, %{}, action: :system_tax_told, tenant: site_id, authorize?: false)
    else
      nil -> {:ok, order}
      {:error, sentence} -> {:error, sentence}
    end
  end

  def tell(order), do: {:ok, order}

  defp attempt(%{id: id, site_id: site_id}) do
    Checkout
    |> Ash.Query.filter(order_id == ^id and is_nil(for_order_id) and state == :settled)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  defp answer(%{site_id: site_id} = order, tax, checkout) do
    {:ok, answer} =
      TaxAnswer.builder(%{
        site_id: site_id,
        cart_id: order.cart_id,
        service: Shapes.at(tax, :service),
        ref: Shapes.at(tax, :ref),
        provider: Shapes.at(tax, :provider),
        key_set: checkout.key_set,
        currency: order.currency,
        in_prices: order.tax_included,
        tax: Old.at(order.tax_minor, order.currency),
        lines: lines(order)
      })

    answer
  end

  defp lines(%{id: id, site_id: site_id, currency: currency}) do
    OrderLine
    |> Ash.Query.for_read(:my_lines, %{order_id: id}, tenant: site_id, authorize?: false)
    |> Ash.read!()
    |> Enum.map(&%{reference: &1.reference, tax: Old.at(&1.tax_minor, currency)})
  end
end
