# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0
defmodule MishkaCommerce.Buyers.Spellings do
  @moduledoc """
  The rows from before both spellings of an email's domain were one (`MishkaCommerce.Buyers.Helpers.email/1`): `mend/1` writes
  the emails of a store's customers, orders and back in stock requests as they are kept now, and the start of a node does it for
  every store.

  Two customers of one mailbox are not merged by it, since a merge is final and moves an order, an address and money: the one who
  has the older spelling keeps it, also when the other came in the same moment, and `twins/1` names the two, for "check and repair" and for the seller to merge
  (`MishkaCommerce.Buyers.Merge`).

  `[:mishka_cms, :commerce_buyers, :respelled]` tells how many rows a store had: `%{count:}` and `%{site_id:}`.
  """

  require Ash.Query

  alias MishkaCommerce.Buyers.{Customer, Helpers}
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Stock.BackInStockRequest
  alias MishkaCommerce.Store.StoreProfile

  @respelled [:mishka_cms, :commerce_buyers, :respelled]

  @doc "Writes the emails of the store as they are kept now, and answers how many were not."
  @spec mend(String.t()) :: non_neg_integer()
  def mend(site_id) do
    count = Enum.sum_by([Customer, Order, BackInStockRequest], &mended(&1, site_id))
    :telemetry.execute(@respelled, %{count: count}, %{site_id: site_id})
    count
  end

  defp mended(resource, site_id) do
    resource
    |> old(site_id)
    |> Enum.reject(&twin(&1, site_id))
    |> Enum.count(&respelled?(&1, site_id))
  end

  defp old(resource, site_id) do
    resource
    |> Ash.Query.filter(in_other_letters)
    |> Ash.Query.sort(:id)
    |> Ash.read!(as_system(site_id))
    |> Enum.filter(&(Helpers.email(&1.email) != &1.email |> to_string() |> String.downcase()))
  end

  defp respelled?(row, site_id) do
    given = %{email: Helpers.email(row.email)}
    opts = [action: :system_respell] ++ as_system(site_id)
    match?({:ok, _row}, Ash.update(row, given, opts))
  end

  defp twin(%Customer{merged_into_id: nil, email: email}, site_id) do
    Customer
    |> Ash.Query.for_read(:list, %{}, as_system(site_id))
    |> Ash.Query.filter(email_is == ^Helpers.email(email) and is_nil(erased_at))
    |> Ash.read_one!()
  end

  defp twin(_one_of_many, _site_id), do: nil

  @doc "The customers of the store who are two by the spelling of their one mailbox: the older spelling first."
  @spec twins(String.t()) :: [{Customer.t(), Customer.t()}]
  def twins(site_id) do
    for %{merged_into_id: nil} = older <- old(Customer, site_id),
        kept = twin(older, site_id),
        do: {older, kept}
  end

  @doc "How many of the store's customers are still kept by the older spelling and are nobody's twin."
  @spec left(String.t()) :: non_neg_integer()
  def left(site_id), do: Customer |> old(site_id) |> Enum.count(&lone?(&1, site_id))

  defp lone?(%{merged_into_id: nil} = customer, site_id), do: twin(customer, site_id) == nil
  defp lone?(_merged, _site_id), do: false

  @doc "Runs at the start of a node: `mend/1` for every store, one after the other."
  @spec mend_all() :: :ok
  def mend_all do
    StoreProfile
    |> Ash.Query.set_context(%{shared: %{private: %{multitenancy: :bypass_all}}})
    |> Ash.Query.select([:site_id])
    |> Ash.Query.sort(:site_id)
    |> Ash.read!(authorize?: false)
    |> Enum.each(&mend(&1.site_id))
  end

  defp as_system(site_id), do: [tenant: site_id, authorize?: false]
end
