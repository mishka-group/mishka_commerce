# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Changes.SaveIntoRecord do
  @moduledoc """
  Saves what a `MishkaCommerce.Custom.FieldsForm` holds into its record, as the person who sent it. The record is read as that
  person first, so one of another store is not there.
  """

  use Ash.Resource.ManualCreate

  @impl true
  def create(%{attributes: %{record: record, record_id: id} = attributes}, _opts, context) do
    opts = [actor: context.actor, tenant: context.tenant || site_of(context.actor)]

    with {:ok, held} <- read(record, id, opts),
         {:ok, saved} <- save(record, held, attributes[:custom] || %{}, opts) do
      facts = Map.merge(attributes, %{id: Ash.UUID.generate(), custom: saved.custom})
      {:ok, struct(MishkaCommerce.Custom.FieldsForm, facts)}
    end
  end

  defp site_of(%{site_id: site_id}), do: site_id
  defp site_of(_nobody), do: nil

  defp read(:order, id, opts), do: MishkaCommerce.get_order(id, opts)
  defp read(:customer, id, opts), do: MishkaCommerce.get_customer(id, opts)

  defp save(:order, order, custom, opts),
    do: MishkaCommerce.save_order_fields(order, custom, opts)

  defp save(:customer, customer, custom, opts),
    do: MishkaCommerce.save_customer_fields(customer, custom, opts)
end
