# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Segments do
  @moduledoc """
  Who is in a segment (`MishkaCommerce.Buyers.Segment`). Its conditions become one Ash filter over the store's
  customers, so a count, the list of who is in it and a discount for it all ask the same question of the database at the
  moment they need the answer. Somebody erased, or merged into another, is in none.

  Who may ask: the page of the segments and their file need the customers permission, by the policies of the resources.
  `names/1`, `holds?/2` and `known?/2` are for a discount, whose seller need not hold it: they say what a segment is called
  and whether the one buyer at the checkout is in it, and nothing of who else is.

  A segment with no condition holds nobody: one that means everybody would be a mistake.
  """

  import Ash.Expr
  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.{Customer, Segment, SegmentFields, SegmentMember}
  alias MishkaCommerce.{Conditions, Events, PluginRun}
  alias MishkaCommerce.Helpers.Reader

  @typedoc "Who fits now, who of them takes emails, and every customer of the store."
  @type standing :: %{
          now: non_neg_integer(),
          mail: non_neg_integer(),
          all: non_neg_integer()
        }

  @at_once 20
  @names for i <- 1..@at_once, do: {:"now_#{i}", :"mail_#{i}"}

  @doc "The customers of the store who fit every one of `conditions`, as a query."
  @spec query([map()], String.t()) :: Ash.Query.t()
  def query(conditions, site_id),
    do: site_id |> everybody() |> Ash.Query.filter(^holding(conditions, site_id))

  defp holding(conditions, site_id), do: Conditions.joined(conditions, SegmentFields, site_id)

  defp everybody(site_id) do
    Customer
    |> Ash.Query.for_read(:list, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(not is_erased)
  end

  @doc "How many fit now, how many of them take emails, and how many customers there are."
  @spec count([map()], String.t()) :: standing()
  def count(conditions, site_id), do: [conditions] |> counts(site_id) |> hd()

  @doc "`count/2` of many lists of conditions of one store, in one query for every #{@at_once} of them."
  @spec counts([[map()]], String.t()) :: [standing()]
  def counts(lists, site_id), do: lists |> Enum.map(&holding(&1, site_id)) |> standings(site_id)

  defp standings(groups, site_id),
    do: groups |> Enum.chunk_every(@at_once) |> Enum.flat_map(&counted(&1, site_id))

  defp counted(groups, site_id) do
    named = Enum.zip(groups, @names)

    aggregates =
      Enum.flat_map(named, fn {group, {now, mail}} ->
        fits = Ash.Query.filter(Customer, ^group)
        [{now, :count, query: fits}, {mail, :count, query: Ash.Query.filter(fits, takes_emails)}]
      end)

    found = site_id |> everybody() |> Ash.aggregate!([{:all, :count} | aggregates])

    for {_group, {now, mail}} <- named,
        do: %{now: found[now], mail: found[mail], all: found.all}
  end

  @doc """
  The numbers above the segments of the store `actor` looks at or, for a master on All stores, of every store: how many
  segments, how many of them a discount is only for, the buyers who are in at least one and take emails, every buyer, and
  the largest segment with its `standing`.
  """
  @spec numbers(map()) :: map()
  def numbers(%{site_id: site_id} = actor) do
    segments =
      Segment
      |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(actor))
      |> Ash.Query.load(:discounts_count)
      |> Ash.read!()

    {stores, each} =
      segments |> Enum.group_by(& &1.site_id) |> Enum.map(&in_any/1) |> Enum.unzip()

    %{
      segments: length(segments),
      used: Enum.count(segments, &(&1.discounts_count > 0)),
      now: Enum.sum_by(stores, & &1.now),
      mail: Enum.sum_by(stores, & &1.mail),
      all: Enum.sum_by(stores, & &1.all),
      largest: each |> List.flatten() |> Enum.max_by(&size/1, fn -> nil end)
    }
  end

  defp size(%{standing: %{now: now}, inserted_at: at}),
    do: {now, DateTime.to_unix(at, :microsecond)}

  defp in_any({site_id, segments}) do
    groups = Enum.map(segments, &holding(&1.conditions, site_id))
    any = Enum.reduce(groups, fn one, any -> expr(^any or ^one) end)
    [in_any | standings] = standings([any | groups], site_id)
    {in_any, Enum.zip_with(segments, standings, &%{&1 | standing: &2})}
  end

  @doc "How many segments the store has, or all the stores of a master."
  @spec saved(map()) :: non_neg_integer()
  def saved(%{site_id: site_id} = actor) do
    Segment
    |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(actor))
    |> Ash.count!()
  end

  @doc "Whether the customer is in the segment now."
  @spec holds?(struct(), struct()) :: boolean()
  def holds?(%{conditions: conditions, site_id: site_id}, %{id: id, site_id: site_id}),
    do: conditions |> query(site_id) |> Ash.Query.filter(id == ^id) |> Ash.exists?()

  def holds?(_segment, _of_another_store), do: false

  @doc "The segments of a store to pick from, `{name, id}` by name, for who makes a discount."
  @spec names(String.t() | nil) :: [{String.t(), String.t()}]
  def names(nil), do: []

  def names(site_id) do
    Segment
    |> Ash.Query.select([:id, :name])
    |> Ash.Query.sort(:name)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(&{&1.name, &1.id})
  end

  @doc "Whether the store has this segment."
  @spec known?(String.t(), String.t()) :: boolean()
  def known?(id, site_id),
    do: Segment |> Ash.Query.filter(id == ^id) |> Ash.exists?(tenant: site_id, authorize?: false)

  @doc """
  Writes down who is in the segment by now and who no longer is, and tells it
  (`commerce:segment:joined`, `commerce:segment:left`), each with the `segment` and the `customer_id`. The first
  time tells nothing: nobody joined a segment by its being made. Two at once write each buyer once.
  """
  @spec refresh(struct()) :: %{joined: [String.t()], left: [String.t()]}
  def refresh(%Segment{} = segment) do
    %{id: id, site_id: site_id, conditions: conditions} = segment
    fits = query(conditions, site_id)

    joined =
      fits
      |> Ash.Query.filter(not exists(memberships, segment_id == ^id))
      |> Ash.Query.select([:id])
      |> Ash.read!()
      |> Enum.map(& &1.id)
      |> join(segment)

    left =
      SegmentMember
      |> Ash.Query.for_read(:read, %{}, tenant: site_id, authorize?: false)
      |> Ash.Query.filter(
        segment_id == ^id and not exists(customer, ^still_fits(conditions, site_id))
      )
      |> Ash.bulk_destroy!(:system_leave, %{},
        tenant: site_id,
        return_records?: true,
        strategy: [:stream],
        authorize?: false
      )
      |> Map.fetch!(:records)
      |> Enum.map(& &1.customer_id)

    if segment.filled_at, do: told(segment, joined, left)
    %{joined: joined, left: left}
  end

  defp still_fits(conditions, site_id),
    do: expr(is_nil(merged_into_id) and not is_erased and ^holding(conditions, site_id))

  defp join([], _segment), do: []

  defp join(ids, %{id: segment_id, site_id: site_id}) do
    ids
    |> Stream.map(&%{segment_id: segment_id, customer_id: &1})
    |> Ash.bulk_create!(SegmentMember, :system_join,
      tenant: site_id,
      authorize?: false,
      return_records?: true
    )
    |> Map.fetch!(:records)
    |> Enum.map(& &1.customer_id)
  end

  defp told(%{id: id, name: name, site_id: site_id}, joined, left) do
    for {event, customers} <- [
          {Events.segment_joined(), joined},
          {Events.segment_left(), left}
        ],
        customer_id <- customers do
      PluginRun.tell(event, %{segment: %{id: id, name: name}, customer_id: customer_id}, site_id)
    end

    :ok
  end

  @doc "Refreshes the segment and marks when."
  @spec keep(struct()) :: {:ok, struct()} | {:error, term()}
  def keep(%Segment{site_id: site_id} = segment) do
    segment
    |> Changeset.for_update(:system_refresh, %{}, tenant: site_id, authorize?: false)
    |> Ash.update()
  end
end
