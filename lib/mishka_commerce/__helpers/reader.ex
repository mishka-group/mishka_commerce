# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Reader do
  @moduledoc """
  Who reads or writes, and in which store: a person of a store in their own, and a master on All stores in every one.

      Product
      |> Ash.Query.for_read(Reader.action(user.site_id, :read, :master_read), %{}, Reader.opts(user))
      |> Ash.read!()

      MishkaCommerce.receive_batch(batch, Reader.acting(user, batch.site_id))
  """

  alias Ash.Query
  alias MishkaCmsCore.Accounts.AdminSite

  @every_store %{shared: %{private: %{multitenancy: :bypass_all}}}

  @doc "The options `user` reads with: in their own store, or in none for a master on All stores."
  @spec opts(map()) :: keyword()
  def opts(%{site_id: site_id} = user), do: [actor: user, tenant: site_id]

  @doc "The action that reads: `own` in the store `site_id`, `master` over every store when there is none."
  @spec action(String.t() | nil, atom(), atom()) :: atom()
  def action(nil, _own, master), do: master
  def action(_site_id, own, _master), do: own

  @doc "The query, whose related rows are read from every store too when there is no `site_id`."
  @spec over(Query.t() | module(), String.t() | nil) :: Query.t()
  def over(query, nil), do: query |> Query.new() |> Query.set_context(@every_store)
  def over(query, _site_id), do: Query.new(query)

  @doc """
  The options `user` writes with in the store `site_id`: themselves in their own, and a master on All stores as that
  store's admin. A person of one store never gets another.
  """
  @spec acting(map(), String.t()) :: keyword()
  def acting(%{site_id: nil} = master, site_id) when is_binary(site_id),
    do: [tenant: site_id, actor: AdminSite.acting(master, site_id)]

  def acting(%{site_id: site_id} = user, site_id), do: [tenant: site_id, actor: user]
end
