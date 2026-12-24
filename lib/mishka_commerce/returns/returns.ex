# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns do
  @moduledoc """
  What buyers send back, for the rest of the extension and for plugins. A person of the store works through the domain
  (`MishkaCommerce.Returns.Domain`), under their own permissions; a buyer asks here, through the page of their order.

  | What | Where |
  |---|---|
  | one return and its way | `MishkaCommerce.Returns.Return` |
  | what can still be sent back | `MishkaCommerce.Returns.Delivered` |
  | the rules, the reasons and the ways | `MishkaCommerce.Returns.Rules`, `Reasons`, `Ways` |
  | the money | `MishkaCommerce.Returns.Settling`, `CreditNote` |
  """

  require Ash.Query

  alias MishkaCommerce.Returns.{Delivered, Return}

  @doc """
  The buyer of `order` asks to send pieces of it back, inside the rules of the store. Whoever calls has proved that it is their order.

      Returns.ask(order, %{reason: "faulty", pieces: [%{line_id: id, quantity: 1}], wants: :money, words: "It hums."})
  """
  @spec ask(struct(), map()) :: {:ok, struct()} | {:error, Ash.Error.t()}
  def ask(%{id: id, site_id: site_id}, given) do
    Return
    |> Ash.Changeset.for_create(:system_ask, Map.put(given, :order_id, id),
      tenant: site_id,
      authorize?: false
    )
    |> Ash.create()
  end

  @doc "The last yes the store gave to a return of the order, while it holds, or nil."
  @spec approved(struct()) :: struct() | nil
  def approved(order) do
    order
    |> Delivered.returns()
    |> Enum.filter(& &1.approved_at)
    |> Enum.max_by(& &1.approved_at, DateTime, fn -> nil end)
  end

  @doc "How many returns the buyer of this one asked for in all, this one with them."
  @spec of_buyer(struct()) :: pos_integer()
  def of_buyer(%{customer_id: nil}), do: 1

  def of_buyer(%{customer_id: customer_id, site_id: site_id}) do
    Return
    |> Ash.Query.filter(customer_id == ^customer_id and not test)
    |> Ash.count!(tenant: site_id, authorize?: false)
  end
end
