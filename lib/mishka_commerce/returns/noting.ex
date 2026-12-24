# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Noting do
  @moduledoc """
  Writes the credit notes (`MishkaCommerce.Returns.CreditNote`). Money that went back is noted as the money of the order is counted
  (`MishkaCommerce.Orders.Changes.Money`), so a refund somebody made on the page of the provider has its note too, and one that is
  heard of twice has one. Store credit is noted by the return that gave it.
  """

  require Ash.Query

  alias MishkaCommerce.Returns.CreditNote

  @doc "A note of `amount` for the order, in the transaction of what happened. nil for a test order and for nothing."
  @spec write(struct(), Money.t(), :money | :credit, String.t() | nil) ::
          {:ok, struct() | nil} | {:error, term()}
  def write(order, amount, kind, return_id \\ nil)
  def write(%{test: true}, _amount, _kind, _return_id), do: {:ok, nil}

  def write(%{id: id, site_id: site_id}, amount, kind, return_id) do
    if Money.positive?(amount) do
      facts = %{order_id: id, amount: amount, kind: kind, return_id: return_id}

      with {:ok, number} <- number(site_id) do
        CreditNote
        |> Ash.Changeset.for_create(:system_write, Map.put(facts, :number, number),
          tenant: site_id,
          authorize?: false
        )
        |> Ash.create()
      end
    else
      {:ok, nil}
    end
  end

  defp number(site_id) do
    profile = MishkaCommerce.store_profile!(tenant: site_id, authorize?: false)

    with {:ok, %{last_credit_note_number: last}} <-
           Ash.update(profile, %{},
             action: :system_next_credit_note,
             tenant: site_id,
             authorize?: false
           ),
         do: {:ok, "CN-#{last}"}
  end

  @doc "Says that the notes of the order's money written since `from` are those of the return."
  @spec of_return(struct(), DateTime.t()) :: :ok
  def of_return(%{id: id, order_id: order_id, site_id: site_id}, from) do
    CreditNote
    |> Ash.Query.filter(
      order_id == ^order_id and is_nil(return_id) and kind == :money and inserted_at >= ^from
    )
    |> Ash.bulk_update!(:system_of_return, %{return_id: id},
      tenant: site_id,
      authorize?: false,
      strategy: [:atomic, :stream]
    )

    :ok
  end
end
