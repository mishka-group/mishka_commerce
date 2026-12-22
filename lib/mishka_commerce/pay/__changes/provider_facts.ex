# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.ProviderFacts do
  @moduledoc """
  What a payment's row keeps of the provider's answer beside what mishka_pay's own kind writes: the way it was
  paid, the provider's fee, how risky the provider found it, and the cart it is for, read from the reference
  Commerce gave the checkout (`"<cart id>:<attempt>"`).

  It runs after mishka_pay read the payment, which happens before the transaction.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Money

  @impl true
  def change(changeset, _opts, _context), do: Changeset.before_action(changeset, &write/1)

  defp write(%{context: %{mishka_pay_payment: %MishkaPay.Payment{} = payment}} = changeset) do
    Changeset.force_change_attributes(changeset, facts(payment))
  end

  defp write(changeset), do: changeset

  @doc "The columns made of `payment`."
  @spec facts(MishkaPay.Payment.t()) :: map()
  def facts(payment) do
    %{
      way: way(payment),
      fee_minor: minor(payment.fee),
      risk_level: payment.risk_level,
      cart_id: cart_id(payment.reference)
    }
  end

  defp way(%{payment_method: way}) when is_binary(way), do: way
  defp way(%{card_brand: brand}) when is_binary(brand), do: "card"
  defp way(_not_said), do: nil

  defp minor(nil), do: nil
  defp minor(money), do: Money.from_pay(money).minor

  defp cart_id(reference) when is_binary(reference) do
    with [id, _attempt] <- String.split(reference, ":"),
         36 <- byte_size(id),
         {:ok, cart_id} <- Ecto.UUID.cast(id) do
      cart_id
    else
      _another_reference -> nil
    end
  end

  defp cart_id(_none), do: nil
end
