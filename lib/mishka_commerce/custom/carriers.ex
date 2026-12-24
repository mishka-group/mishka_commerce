# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Carriers do
  @moduledoc """
  The records that have custom fields, by the word a field has for them (`MishkaCommerce.Custom.Field.records/0`), and what is
  the same for each.
  """

  require Ash.Query

  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Catalogue.{Collection, Product, Variant}
  alias MishkaCommerce.Orders.Order

  @doc "The resource a field of `record` is on."
  @spec resource(atom()) :: module()
  def resource(:product), do: Product
  def resource(:variant), do: Variant
  def resource(:order), do: Order
  def resource(:customer), do: Customer
  def resource(:collection), do: Collection

  @doc "How many records of each kind the store has, such as the 90 in 48 of 90. Test orders and deleted collections are none."
  @spec counts(String.t()) :: %{atom() => non_neg_integer()}
  def counts(site_id) do
    Map.new([:product, :variant, :order, :customer, :collection], fn record ->
      count = record |> there() |> Ash.count!(tenant: site_id, authorize?: false)
      {record, count}
    end)
  end

  defp there(:order), do: Ash.Query.filter(Order, not test)
  defp there(:collection), do: Ash.Query.filter(Collection, is_nil(removed_at))
  defp there(record), do: record |> resource() |> Ash.Query.new()

  @doc "Takes what `ids` have under `key` out of them."
  @spec forget(atom(), [String.t()], String.t(), String.t()) :: :ok
  def forget(record, ids, key, site_id) do
    %Ash.BulkResult{status: :success} =
      record
      |> resource()
      |> Ash.Query.filter(id in ^ids)
      |> Ash.bulk_update!(:system_forget_field, %{key: key},
        tenant: site_id,
        authorize?: false,
        strategy: :stream,
        notify?: false
      )

    :ok
  end
end
