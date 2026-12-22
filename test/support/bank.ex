# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

# Settling by hand is newer than mishka_pay 0.0.4.
if :offline_payment in MishkaPay.Ash.Resource.Kinds.kinds() do
  defmodule MishkaCommerce.Test.Bank do
    @moduledoc """
    A provider of another package whose payments a person settles, as a plugin may bring one. It tells whoever calls it
    what a refund was asked with.
    """

    use MishkaPay.Provider,
      id: "test_bank",
      label: "The bank of a test",
      capabilities: [:checkout, :refund, :by_hand]

    alias MishkaPay.{Checkout, Payment, Refund}

    @impl true
    def credential_fields, do: []

    @impl true
    def checkout(%Checkout{} = checkout, _keys) do
      id = "#{checkout.reference}/#{checkout.items |> hd() |> Map.fetch!(:amount)}"
      {:ok, %{checkout | id: id, payment_id: id, url: "https://bank.test", status: :open}}
    end

    @impl true
    def fetch_checkout(id, _keys) do
      {:ok,
       struct(Checkout,
         provider: "test_bank",
         id: id,
         payment_id: id,
         status: :open,
         reference: reference(id)
       )}
    end

    @impl true
    def fetch_payment(id, _keys) do
      Payment.builder(%{
        provider: "test_bank",
        id: id,
        amount: Money.new("USD", "50.00"),
        status: :pending,
        reference: reference(id),
        created_at: DateTime.utc_now()
      })
    end

    @impl true
    def refund(%Refund{} = refund, _keys) do
      send(self(), {:refund, refund.by, refund.note})
      {:ok, %{refund | id: "back", status: :succeeded}}
    end

    @impl true
    def mark_paid(_received, _keys), do: {:error, RuntimeError.exception("not in a test")}

    @impl true
    def cancel_payment(_id, _keys, _opts), do: {:error, RuntimeError.exception("not in a test")}

    defp reference(id), do: id |> String.split("/") |> hd()
  end
end
