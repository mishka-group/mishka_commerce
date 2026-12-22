# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Rates do
  @moduledoc """
  Works out what a cart may choose (`MishkaCommerce.Delivery.offers/2`, the way in): the rates of the zone, the
  couriers that are asked live, the store's own delivery and its pickup places, in that order.

  The rates Commerce works out itself take no process. A plugin's rate and each courier run in one of their own, all at
  the same time under one limit. The slow, the broken and the refusing are left out with the reason, and what they
  answer is checked as any other package's input: a price is a whole number of the store's currency, or there is none.
  One wrong offer of a courier makes its whole answer wrong, since nobody can say which of the others is right.

  A buyer who gave a whole address is near the shop or is not. One who gave none yet is offered the store's own delivery
  with what it depends on.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.{Answer, Facts, Kinds, Request}
  alias MishkaCommerce.{Failure, PluginRun, Plugins}
  alias MishkaCommerce.Plugin.{Carrier, Rate}
  alias MishkaGervaz.Messages

  @events [:mishka_cms, :commerce_delivery]
  @limit 2_500

  @doc "The answer for a request. `limit:` is how long the plugins may take together, in milliseconds."
  @spec offers(Request.t(), keyword()) :: {:ok, Answer.t()} | {:error, :not_a_store}
  def offers(%Request{} = asked, opts \\ []) do
    started = System.monotonic_time()

    case Facts.of(asked) do
      nil ->
        {:error, :not_a_store}

      facts ->
        answer = answer(asked, facts, Keyword.get(opts, :limit, @limit))
        heard(answer, started)
        {:ok, answer}
    end
  end

  defp answer(%{items: 0} = asked, facts, _limit), do: built(asked, facts, :nothing_to_send, [])

  defp answer(asked, %{currency: currency, country: country, box_grams: box} = facts, limit) do
    grams = asked.weight_grams + box
    request = %{asked | currency: currency, country: country, weight_grams: grams}

    found =
      zone_offers(facts.zone, request, limit) ++
        local(facts.local, request) ++ Enum.map(facts.pickup, &{:ok, pickup(&1)})

    built(asked, facts, status(found, facts.zone), found)
  end

  defp status(found, zone) do
    cond do
      Enum.any?(found, &match?({:ok, _offer}, &1)) -> :offered
      is_nil(zone) -> :no_zone
      zone.paused -> :zone_paused
      true -> :no_rate
    end
  end

  defp built(asked, facts, status, found) do
    {:ok, answer} =
      Answer.builder(%{
        site_id: asked.site_id,
        currency: facts.currency,
        country: facts.country,
        estimate: is_nil(asked.country),
        status: status,
        zone: facts.zone && Map.take(facts.zone, [:id, :name]),
        offers: for({:ok, offer} <- found, do: offer),
        left_out: for({:left_out, left} <- found, left.why != :none, do: left)
      })

    answer
  end

  defp zone_offers(nil, _request, _limit), do: []
  defp zone_offers(%{paused: true}, _request, _limit), do: []

  defp zone_offers(%{rates: rates}, %{site_id: site_id} = request, limit) do
    asked = Enum.map(rates, &{:rate, &1}) ++ Enum.map(carriers(site_id), &{:carrier, &1})

    slow = Enum.reject(asked, &built_in?/1)
    answers = slow |> together(request, limit) |> Map.new()

    Enum.flat_map(asked, fn one ->
      if built_in?(one), do: [own(one, request)], else: Map.fetch!(answers, one)
    end)
  end

  defp built_in?({:rate, %{kind: kind}}), do: kind in Kinds.built_in()
  defp built_in?(_carrier), do: false

  defp carriers(site_id) do
    if Delivery.on?(:live_prices, site_id), do: Plugins.all(Carrier, site_id), else: []
  end

  defp own({:rate, rate}, request), do: {:ok, of_rate(rate, Kinds.price(rate, request))}

  defp of_rate(%{id: id, name: name, takes: takes}, minor),
    do: %{key: "rate:" <> id, kind: :rate, name: name, takes: takes, price_minor: minor}

  defp together([], _request, _limit), do: []

  defp together(asked, request, limit) do
    tasks =
      Enum.map(asked, fn one ->
        ask = Messages.in_caller_locale(fn -> ask(one, request) end)
        Task.Supervisor.async_nolink(PluginRun.supervisor(), ask)
      end)

    tasks
    |> Task.yield_many(timeout: limit, on_timeout: :kill_task)
    |> Enum.zip_with(asked, fn {_task, reply}, one -> {one, heard(one, reply, request)} end)
  end

  defp ask({:rate, %{kind: kind, data: data, site_id: site_id}}, request) do
    case Plugins.fetch(Rate, kind, site_id) do
      {:ok, plugin} -> Failure.guarded(plugin, :price, [data, request])
      :error -> :off
    end
  end

  defp ask({:carrier, plugin}, %{site_id: site_id} = request) do
    case Failure.guarded(plugin, :state, [site_id]) do
      {:ok, :on} -> Failure.guarded(plugin, :rates, [request])
      {:ok, {:off, _why}} -> :off
      _failed -> :error
    end
  end

  defp heard(one, reply, %{site_id: site_id} = request) do
    outcome =
      case reply do
        {:ok, answer} -> read(one, answer, request)
        {:exit, _reason} -> :failed
        nil -> :slow
      end

    case outcome do
      offers when is_list(offers) ->
        offers

      why ->
        left_out(one, why, site_id)
        [{:left_out, %{name: name(one), why: why}}]
    end
  end

  defp read({:rate, rate}, {:ok, {:ok, minor}}, _request) when is_integer(minor) and minor >= 0,
    do: checked([of_rate(rate, minor)])

  defp read({:rate, _rate}, {:ok, :none}, _request), do: :none

  defp read({:carrier, plugin}, {:ok, {:ok, offers}}, request) when is_list(offers),
    do: offers |> Enum.map(&of_carrier(&1, plugin, request)) |> checked()

  defp read({:carrier, _plugin}, {:ok, {:error, _sentence}}, _request), do: :refused
  defp read(_one, :off, _request), do: :off
  defp read(_one, :error, _request), do: :failed
  defp read(_one, _something_else, _request), do: :wrong_answer

  defp checked(offers) do
    built = Enum.map(offers, &(&1 && Answer.Offers.builder(&1)))
    keys = Enum.map(offers, &(&1 && &1.key))

    if Enum.all?(built, &match?({:ok, _offer}, &1)) and Enum.uniq(keys) == keys,
      do: Enum.map(offers, &{:ok, &1}),
      else: :wrong_answer
  end

  defp of_carrier(
         %{service: service, name: name, price_minor: minor, currency: currency} = offer,
         plugin,
         %{currency: currency}
       )
       when is_binary(service) do
    %{key: key, label: label} = plugin.__contract_values__()

    %{
      key: "carrier:#{key}:#{service}",
      kind: :carrier,
      name: name,
      takes: offer[:takes] || "",
      carrier: label,
      price_minor: minor
    }
  end

  defp of_carrier(_wrong, _plugin, _request), do: nil

  defp name({:rate, %{name: name}}), do: name
  defp name({:carrier, plugin}), do: plugin.__contract_values__().label

  defp local(nil, _request), do: []

  defp local(%{from_minor: from} = local, %{subtotal_minor: cart} = request) do
    name = gettext("Local delivery")

    case near(local, request) do
      :outside ->
        [{:left_out, %{name: name, why: :outside}}]

      _near when cart < from ->
        [{:left_out, %{name: name, why: :below_smallest, minor: from}}]

      near ->
        offer = %{
          key: "local",
          kind: :local,
          name: name,
          takes: arrives(local.arrives),
          price_minor: local.price_minor
        }

        [{:ok, depends(offer, near)}]
    end
  end

  defp depends(offer, :near), do: offer
  defp depends(offer, unknown), do: Map.put(offer, :depends_on, unknown)

  defp near(%{by: :postcode}, %{postcode: code}) when code in [nil, ""], do: :postcode

  defp near(%{by: :postcode, postcodes: codes}, %{postcode: code}) do
    typed = plain(code)
    if Enum.any?(codes, &String.starts_with?(typed, plain(&1))), do: :near, else: :outside
  end

  defp near(%{by: :distance, distance: most}, %{distance: far})
       when is_number(far) and far <= most,
       do: :near

  defp near(%{by: :distance}, %{distance: far}) when is_number(far), do: :outside

  defp near(%{by: :distance}, %{postcode: code}) when code in [nil, ""], do: :distance
  defp near(%{by: :distance}, _request), do: :outside

  defp plain(code), do: code |> String.upcase() |> String.replace([" ", "-"], "")

  defp pickup(%{id: id, name: name, ready_in: ready}) do
    %{
      key: "pickup:" <> id,
      kind: :pickup,
      name: Localized.plain("default", gettext_noop("Pick up at {$place}"), place: name),
      takes: ready(ready),
      price_minor: 0,
      pickup_point_id: id
    }
  end

  @doc "When the store's own delivery arrives, in words."
  @spec arrives(:same | :next | :pick) :: String.t()
  def arrives(:same), do: gettext("the same day, for an order before 14:00")
  def arrives(:next), do: gettext("the next working day")
  def arrives(:pick), do: gettext("on a day the buyer picks")

  @doc "How soon an order can be fetched, in words."
  @spec ready(atom()) :: String.t()
  def ready(:hour), do: gettext("ready in 1 hour")
  def ready(:two_hours), do: gettext("ready in 2 hours")
  def ready(:four_hours), do: gettext("ready in 4 hours")
  def ready(:next_day), do: gettext("ready the next working day")

  defp left_out(one, why, site_id) do
    kind = elem(one, 0)

    :telemetry.execute(@events ++ [:left_out], %{count: 1}, %{
      site_id: site_id,
      kind: kind,
      why: why
    })
  end

  defp heard(%Answer{site_id: site_id, status: status, offers: offers}, started) do
    :telemetry.execute(
      @events ++ [:offers],
      %{count: length(offers), duration: System.monotonic_time() - started},
      %{site_id: site_id, status: status}
    )
  end
end
