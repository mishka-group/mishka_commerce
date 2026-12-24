# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Helpers.Scope do
  @moduledoc """
  Whose numbers a person reads: the stores, the day it is in each, and a grouped query over their rows alone.

  Ash has no "group by", so the sums of a card are written with Ecto over a query of Ash. `query/3` makes that query as the person
  who asks: the policies of the resource are part of it, so who may not read the rows gets a sum of none. It names their store,
  since such a query is of every store until its filter says one. `run_queries?: false` is what has the policies written into the
  query: without it Ash asks the database itself, and answers a query with none of them in it.
  """

  import Ash.Expr
  import Ecto.Query, only: [exclude: 2]

  require Ash.Query

  alias AshPostgres.DataLayer.Info
  alias MishkaCommerce.Helpers.{Days, Reader}
  alias MishkaCommerce.Store.StoreProfile

  @doc "The stores `user` reads: their own, or every one for a master on All stores."
  @spec stores(map()) :: [StoreProfile.t()]
  def stores(%{site_id: site_id} = user) do
    StoreProfile
    |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
    |> Ash.Query.select([:site_id, :time_zone, :currency, :goal, :state, :last_order_number])
    |> Ash.read!(authorize?: false)
  end

  @doc "The day it is now in the stores, the latest one when they are not all in the same."
  @spec today([StoreProfile.t()]) :: Date.t()
  def today([]), do: Date.utc_today()

  def today(stores) do
    now = DateTime.utc_now()
    stores |> Enum.map(&Days.day(now, &1.time_zone)) |> Enum.max(Date)
  end

  @doc "The filter of the rows whose `day` is `back` days before today, each by the calendar of its own store."
  @spec on([StoreProfile.t()], non_neg_integer()) :: Ash.Expr.t()
  def on(stores, back \\ 0) do
    now = DateTime.utc_now()

    stores
    |> Enum.group_by(&Days.day(now, &1.time_zone), & &1.site_id)
    |> Enum.reduce(expr(false), fn {day, ids}, any ->
      expr(^any or (site_id in ^ids and day == ^Date.add(day, -back)))
    end)
  end

  @doc "The filter of the rows whose moment `field` is on or after the day `from`, by the clock of their own store."
  @spec since([StoreProfile.t()], atom(), Date.t()) :: Ash.Expr.t()
  def since(stores, field, from) do
    stores
    |> Enum.group_by(& &1.time_zone, & &1.site_id)
    |> Enum.reduce(expr(false), fn {zone, ids}, any ->
      expr(^any or (site_id in ^ids and ^ref(field) >= ^Days.begins(from, zone)))
    end)
  end

  @doc "The rows of `resource` that fit `filter` and that `user` may read, as a query of Ecto with nothing selected."
  @spec query(module(), map(), Ash.Expr.t()) :: Ecto.Query.t()
  def query(resource, %{site_id: site_id} = user, filter) do
    fits = if site_id, do: expr(site_id == ^site_id and ^filter), else: filter

    {:ok, true, allowed} =
      resource
      |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
      |> Ash.Query.filter(^fits)
      |> Ash.can(user, run_queries?: false, alter_source?: true)

    {:ok, rows} = allowed |> Ash.Query.unset(:sort) |> Ash.Query.data_layer_query()
    exclude(rows, :select)
  end

  @doc "The rows the grouped query answers."
  @spec all(Ecto.Query.t(), module()) :: [term()]
  def all(query, resource), do: Info.repo(resource, :read).all(query)
end
