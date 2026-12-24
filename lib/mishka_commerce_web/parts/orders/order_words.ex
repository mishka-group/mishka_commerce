# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.OrderWords do
  @moduledoc """
  The words of an order: how its money stands, how far its parcel is, how it was paid and how old it is. The list and the
  page of one order say them the same.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerce.Countries
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Orders.Flow
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Plugin.PayWay
  alias MishkaCommerceWeb.Design

  @core ~w(placed paid packed shipped delivered)
  @late 2

  @doc "The steps of one store as `{label, key}`, none for a master on All stores."
  @spec steps(String.t() | nil) :: [{String.t(), String.t()}]
  def steps(nil), do: []
  def steps(site_id), do: for(%{label: label, key: key} <- Flow.steps(site_id), do: {label, key})

  @doc "The page of one order."
  @spec path(map() | String.t()) :: String.t()
  def path(%{id: id}), do: path(id)
  def path(id) when is_binary(id), do: "/admin/dashboard/commerce/orders/" <> id

  @doc "The pill of its money."
  @spec payment(map()) :: Design.entry()
  def payment(%{disputed: true}), do: Design.entry(:payment, :disputed)

  def payment(%{state: state, paid: paid, payment_state: money}) do
    if state == :ended and Money.zero?(paid),
      do: Design.entry(:payment, :cancelled),
      else: Design.entry(:payment, money)
  end

  @doc "The pill of its parcel."
  @spec delivery(map()) :: Design.entry()
  def delivery(%{state: :ended}), do: Design.entry(:delivery, :cancelled)
  def delivery(%{state: :on_hold}), do: Design.entry(:delivery, :on_hold)

  def delivery(%{payment_state: :refunded, stage: stage}) when stage in [:placed, :paid, :packed],
    do: Design.entry(:delivery, :money_back)

  def delivery(%{step_key: key, step_label: "" <> label, stage: stage})
      when key not in @core and stage in [:paid, :packed],
      do: Design.pill(:info, label)

  def delivery(%{stage: :placed}), do: Design.entry(:delivery, :waits)

  def delivery(%{stage: :paid} = order) do
    cond do
      Path.pickup?(order) -> Design.entry(:delivery, :to_get_ready)
      order.delivery == nil -> Design.entry(:delivery, :nothing_to_ship)
      true -> Design.entry(:delivery, :to_ship)
    end
  end

  def delivery(%{stage: :packed} = order),
    do: Design.entry(:delivery, if(Path.pickup?(order), do: :ready_for_pickup, else: :packed))

  def delivery(%{stage: :shipped}), do: Design.entry(:delivery, :on_its_way)

  def delivery(%{stage: :delivered} = order),
    do: Design.entry(:delivery, if(Path.pickup?(order), do: :handed_over, else: :delivered))

  @doc "How it was paid, by the key of the way. A way whose plugin is gone says its key."
  @spec way(String.t() | nil, String.t() | nil) :: String.t()
  def way(key, site_id), do: way(key, site_id, & &1.label)

  @doc "How `order` was paid, for the seller. What the buyer took along at once was no delivery, so cash is called cash there."
  @spec paid_by(map()) :: String.t()
  def paid_by(%{payment_way: key, site_id: site_id} = order) do
    if Path.handed?(order),
      do: way(key, site_id, &(&1.held_label || &1.label)),
      else: way(key, site_id)
  end

  defp way(nil, _site_id, _called), do: gettext("Nothing to pay")

  defp way(key, site_id, called) do
    {provider, method} =
      case String.split(key, ":", parts: 2) do
        [provider, method] -> {provider, method}
        [provider] -> {provider, nil}
      end

    case PayWay.find(provider, method, site_id) do
      {:ok, plugin} -> called.(plugin.info())
      _gone -> MishkaPay.Provider.label_of(provider)
    end
  end

  @doc "The way it is sent, as it was called when it was picked."
  @spec sent(map()) :: String.t()
  def sent(%{delivery: nil}), do: gettext("Handed over by the store")
  def sent(%{delivery: delivery}), do: Shapes.at(delivery, :name) || gettext("Delivery")

  @doc "What happens to the order once its money is there."
  @spec once_paid(map()) :: String.t()
  def once_paid(order) do
    if Path.handed?(order),
      do: gettext("Then the order is done: the buyer has it already."),
      else: gettext("Then the order can be packed.")
  end

  @doc "What was `said` of an order whose money was let through just now, and where that leaves it."
  @spec let_through(String.t(), map()) :: String.t()
  def let_through(said, %{stage: stage} = order) do
    cond do
      Path.handed?(order) ->
        said <> " " <> gettext("The buyer has it already, so this order is done.")

      stage in [:placed, :paid] ->
        said <> " " <> gettext("It can be packed now.")

      true ->
        said
    end
  end

  @doc "Whether somebody should have packed it by now, and how long it waits."
  @spec age(map()) :: {:late, String.t()} | {:ok, nil}
  def age(%{state: state, stage: stage, paid_at: %DateTime{} = at})
      when state in [:open, :on_hold] do
    late? = state == :on_hold or DateTime.diff(DateTime.utc_now(), at, :day) >= @late

    if stage == :paid and late?,
      do: {:late, gettext("paid {$ago}", ago: Localized.ago(at))},
      else: {:ok, nil}
  end

  def age(_order), do: {:ok, nil}

  @doc "Whom it is for: the name, the email, or that nobody said."
  @spec buyer(map()) :: String.t()
  def buyer(%{customer_name: name}) when is_binary(name) and name != "", do: name
  def buyer(%{email: email}) when email not in [nil, ""], do: Helpers.readable(email)
  def buyer(_nobody), do: gettext("No name")

  @doc "Where it goes in a few words: the city and the country, or the pickup."
  @spec place(map()) :: String.t() | nil
  def place(%{delivery: delivery, ship_to: ship_to}) do
    case {Shapes.at(Shapes.at(delivery, :pickup), :name), ship_to} do
      {"" <> name, _any} -> gettext("Picks it up: {$place}", place: name)
      {_none, nil} -> nil
      {_none, place} -> city(Shapes.at(place, :city), Shapes.at(place, :country))
    end
  end

  defp city(city, country) when city in [nil, ""], do: country(country)
  defp city(city, nil), do: city
  defp city(city, country), do: "#{city}, #{country(country)}"

  @doc "The name of a country, or nothing."
  @spec country(String.t() | nil) :: String.t() | nil
  def country(nil), do: nil
  def country(country), do: Countries.name(country)

  @region_first ~w(US CA AU)

  @doc """
  The lines of the address it goes to, none for an order that has none. The town is written as the country writes it:
  `Portland, OR 97214` in the United States, Canada and Australia, `97214 Portland` elsewhere.
  """
  @spec address(map()) :: [String.t()]
  def address(%{ship_to: nil}), do: []

  def address(%{ship_to: place}) do
    at = &Shapes.at(place, &1)
    street = Enum.map([:name, :company, :line1, :line2], at)
    town = town(at.(:country), at.(:city), at.(:region), at.(:postcode))

    Enum.reject(street ++ town ++ [country(at.(:country))], &(&1 in [nil, ""]))
  end

  defp town(country, city, region, postcode) when country in @region_first,
    do: [together([together([city, region], ", "), postcode], " ")]

  defp town(_elsewhere, city, region, postcode), do: [together([postcode, city], " "), region]

  defp together(parts, between),
    do: parts |> Enum.reject(&(&1 in [nil, ""])) |> Enum.join(between)

  @doc "How many orders."
  @spec orders(non_neg_integer()) :: String.t()
  def orders(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} order}}\n* {{{$count} orders}}",
      count: count
    )
  end

  @doc "How many items."
  @spec items(non_neg_integer()) :: String.t()
  def items(count) do
    gettext(".input {$count :number}\n.match $count\none {{{$count} item}}\n* {{{$count} items}}",
      count: count
    )
  end
end
