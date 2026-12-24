# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Pace do
  @moduledoc """
  How fast a store sends and how its couriers do, over the parcels that left in the last 30 days, at most the last 1,000 of them:

      Pace.of(user)
      #=> %{count: 41, to_leave: 68_400, on_time: 92, back: 2, postage: %Money{}, couriers: [%{name: "Fast Post", count: 30, on_time: 95}]}

  `to_leave` is the middle of the seconds from paid to handed over, `on_time` the share of the parcels that arrived by the day their courier said, `back` how many of a
  hundred came back. Each is nil while nothing says it. `postage` is the middle price of a label, and nil for who may not see what the store pays.

  A parcel whose courier named no day is in no share, and one that is fetched is no parcel of a courier. A test is in nothing.
  """

  require Ash.Query

  alias MishkaCommerce.Delivery.Shipment
  alias MishkaCommerce.Helpers.Reader

  @days 30
  @most 1_000

  @type pace :: %{
          count: non_neg_integer(),
          to_leave: non_neg_integer() | nil,
          on_time: 0..100 | nil,
          back: 0..100 | nil,
          postage: Money.t() | nil,
          couriers: [%{name: String.t(), count: pos_integer(), on_time: 0..100 | nil}]
        }

  @doc "The numbers of the stores `user` reads."
  @spec of(map()) :: pace()
  def of(%{site_id: site_id} = user) do
    parcels =
      Shipment
      |> Ash.Query.filter(not test and way == :sent and handed_at > ago(^@days, :day))
      |> Ash.Query.sort(handed_at: :desc)
      |> Ash.Query.limit(@most)
      |> Reader.over(site_id)
      |> Ash.Query.for_read(
        Reader.action(site_id, :read, :master_read),
        %{},
        Reader.opts(user)
      )
      |> Ash.Query.load(:paid_at)
      |> Ash.read!()

    %{
      count: length(parcels),
      to_leave:
        middle(
          for %{paid_at: %DateTime{} = paid} = parcel <- parcels,
              do: DateTime.diff(parcel.handed_at, paid)
        ),
      on_time: on_time(parcels),
      back: share(parcels, &(&1.state == :back)),
      postage: postage(parcels),
      couriers: couriers(parcels)
    }
  end

  defp couriers(parcels) do
    parcels
    |> Enum.reject(&(&1.carrier_name in [nil, ""]))
    |> Enum.group_by(& &1.carrier_name)
    |> Enum.map(fn {name, theirs} ->
      %{name: name, count: length(theirs), on_time: on_time(theirs)}
    end)
    |> Enum.sort_by(&{-&1.count, &1.name})
  end

  defp on_time(parcels) do
    parcels
    |> Enum.filter(&(&1.state == :delivered and &1.expected_at != nil and &1.delivered_at != nil))
    |> share(&(DateTime.compare(&1.delivered_at, &1.expected_at) != :gt))
  end

  defp share([], _which), do: nil
  defp share(all, which), do: round(Enum.count(all, which) * 100 / length(all))

  defp postage(parcels) do
    costs = for %{label_cost: %Money{} = cost} <- parcels, do: cost

    with [%{currency: currency} | _more] <- costs,
         true <- Enum.all?(costs, &(&1.currency == currency)) do
      costs |> Enum.sort_by(& &1.amount, Decimal) |> Enum.at(div(length(costs), 2))
    else
      _none_or_many -> nil
    end
  end

  defp middle([]), do: nil
  defp middle(numbers), do: numbers |> Enum.sort() |> Enum.drop(div(length(numbers), 2)) |> hd()
end
