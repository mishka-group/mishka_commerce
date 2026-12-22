# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.MakeForForm do
  @moduledoc """
  Runs a `MishkaCommerce.Offers.CodesForm` on its discount, as the person who sent it.

  A master on All stores has no store of their own, so the discount says whose it is.
  """

  use Ash.Resource.ManualCreate

  @impl true
  def create(changeset, _opts, %{actor: actor, tenant: tenant}) do
    %{discount_id: id, count: count} = attributes = changeset.attributes
    prefix = attributes[:prefix]

    with {:ok, discount} <- discount(id, actor, tenant),
         {:ok, _discount} <-
           MishkaCommerce.make_discount_codes(discount, count, %{prefix: prefix},
             actor: actor,
             tenant: discount.site_id
           ) do
      made = [id: Ash.UUID.generate(), discount_id: id, prefix: prefix, count: count]
      {:ok, struct(changeset.resource, made)}
    end
  end

  defp discount(id, actor, nil), do: MishkaCommerce.master_get_discount(id, actor: actor)

  defp discount(id, actor, tenant),
    do: MishkaCommerce.get_discount(id, actor: actor, tenant: tenant)
end
