# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.ProviderFacts do
  @moduledoc """
  What a payment's row keeps of the provider's answer beside what mishka_pay's own kind writes: the way it was
  paid, the provider's fee and how risky the provider found it.

  `synced_at` is when the provider was asked, not when it answered: of two answers the one asked for later is kept,
  so a slow old one never takes a payment a step back.

  It runs after mishka_pay read the payment, which happens before the transaction.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Money

  @impl true
  def change(changeset, _opts, _context), do: Changeset.before_action(changeset, &write/1)

  defp write(%{context: %{mishka_pay_payment: %MishkaPay.Payment{} = payment}} = changeset) do
    asked_at = changeset.context[:asked_at] || DateTime.utc_now()
    facts = payment |> facts() |> Map.put(:synced_at, asked_at)
    Changeset.force_change_attributes(changeset, facts)
  end

  defp write(changeset), do: changeset

  @doc "The columns made of `payment`."
  @spec facts(MishkaPay.Payment.t()) :: map()
  def facts(payment) do
    %{
      way: way(payment),
      fee_minor: minor(payment.fee),
      risk_level: payment.risk_level
    }
  end

  defp way(%{payment_method: way}) when is_binary(way), do: way
  defp way(%{card_brand: brand}) when is_binary(brand), do: "card"
  defp way(_not_said), do: nil

  defp minor(nil), do: nil
  defp minor(money), do: Money.from_pay(money).minor
end
