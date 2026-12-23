# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Rates do
  @moduledoc """
  Works out what a cart may choose (`MishkaCommerce.Delivery.offers/2`, the way in): the rates of the zone, the
  couriers that are asked live, the store's own delivery and its pickup places, in that order.

  The rates Commerce works out itself take no process. A plugin's rate, each courier and the plugin that measures a distance run
  in one of their own, all at the same time under one limit. The slow, the broken and the refusing are left out with the
  reason, and what they answer is checked as any other package's input: a price is an amount in the store's currency
  below what a delivery can cost, or there is none. One wrong offer of a courier makes its whole answer wrong, since nobody can say
  which of the others is right.

  **No plugin is asked inside a transaction**: a slow one would hold the connection and its locks for seconds. It is a mistake in
  the code, so it raises. An answer with no plugin to ask may be worked out anywhere.

  A courier is asked when it is known where the parcel goes and what it weighs. For an estimate, and for a cart with a product
  that has no weight, it is left out without a call.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias AshPostgres.DataLayer.Info
  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.{Answer, Facts, Kinds, Near, Request, ShippingZone}
  alias MishkaCommerce.Delivery.Helpers.WholeNumbers
  alias MishkaCommerce.{Failure, PluginRun, Plugins}
  alias MishkaCommerce.Plugin.{Carrier, Distance, Rate}
  alias MishkaGervaz.Messages
  alias MishkaPay.Money, as: PayMoney

  @events [:mishka_cms, :commerce_delivery]
  @limit 2_500

  @doc "The answer for a request. `limit:` is how long the plugins may take together, in milliseconds."
  @spec offers(Request.t(), keyword()) ::
          {:ok, Answer.t()} | {:error, :not_a_store | :another_currency}
  def offers(%Request{} = asked, opts \\ []) do
    started = System.monotonic_time()

    case Facts.of(asked) do
      nil ->
        {:error, :not_a_store}

      facts ->
        if of_store?(asked, facts) do
          answer = answer(asked, facts, Keyword.get(opts, :limit, @limit))
          heard(answer, started)
          {:ok, answer}
        else
          {:error, :another_currency}
        end
    end
  end

  defp of_store?(%{subtotal: nil}, _facts), do: true

  defp of_store?(%{subtotal: %Money{currency: own}}, %{currency: currency}),
    do: to_string(own) == currency

  defp answer(%{items: 0} = asked, facts, _limit), do: built(asked, facts, :nothing_to_send, [])

  defp answer(asked, facts, limit) do
    request = settled(asked, facts)
    asks = asks(facts.zone, request)
    distance = distance(facts, request)
    answers = together(for({:ask, one} <- asks, do: one) ++ distance, request, limit)
    near = %{request | distance: request.distance || Enum.find_value(distance, &answers[&1])}

    found =
      Enum.flat_map(asks, &found(&1, answers, request)) ++
        local(facts.local, near) ++ Enum.map(facts.pickup, &{:ok, pickup(&1, facts.currency)})

    built(asked, facts, status(found, facts.zone), Enum.map(found, &in_zone(&1, facts.zone)))
  end

  defp settled(asked, %{currency: currency, country: country, box: box} = facts) do
    %{
      asked
      | currency: currency,
        country: country,
        subtotal: asked.subtotal || Money.zero(currency),
        estimate: is_nil(asked.country),
        weight_grams:
          asked.weight_grams && asked.weight_grams + if(box, do: box.weight_grams, else: 0),
        box: asked.box || box(box),
        ship_from: asked.ship_from || facts.ship_from
    }
  end

  defp box(nil), do: nil
  defp box(box), do: Map.take(box, [:name, :length_mm, :width_mm, :height_mm, :weight_grams])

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
        unweighed: asked.unweighed,
        asks_postcode: asks_postcode?(facts, asked),
        status: status,
        zone: facts.zone && Map.take(facts.zone, [:id, :name]),
        offers: for({:ok, offer} <- found, do: as_offered(offer, asked)),
        left_out: for({:left_out, left} <- found, left.why != :none, do: left)
      })

    answer
  end

  defp as_offered(%{price: price} = offer, asked),
    do:
      Map.merge(offer, %{estimate: guess?(offer, asked), price_minor: WholeNumbers.minor(price)})

  defp guess?(%{kind: kind}, %{country: country}), do: is_nil(country) and kind != :pickup

  defp asks_postcode?(%{local: %{by: :postcode}}, _asked), do: true
  defp asks_postcode?(%{local: %{by: :distance}}, %{site_id: site_id}), do: measures?(site_id)

  defp asks_postcode?(%{zone: %{paused: false, rates: rates}}, %{site_id: site_id}),
    do: carriers(site_id) != [] or not Enum.all?(rates, &(&1.kind in Kinds.built_in()))

  defp asks_postcode?(_facts, _asked), do: false

  defp in_zone({:ok, %{kind: kind} = offer}, %{id: id, name: name})
       when kind in [:rate, :carrier],
       do: {:ok, Map.merge(offer, %{zone_id: id, zone_name: name})}

  defp in_zone(found, _zone), do: found

  @doc "Whether a plugin of the store says how far a buyer is, so its own delivery can go by a distance."
  @spec measures?(String.t()) :: boolean()
  def measures?(site_id), do: Plugins.all(Distance, site_id) != []

  ## Who is asked

  defp asks(nil, _request), do: []
  defp asks(%ShippingZone{paused: true}, _request), do: []

  defp asks(%ShippingZone{rates: rates}, %{site_id: site_id} = request),
    do: Enum.map(rates, &rate/1) ++ Enum.map(carriers(site_id), &carrier(&1, request))

  defp rate(%{kind: kind} = rate),
    do: if(kind in Kinds.built_in(), do: {:own, rate}, else: {:ask, {:rate, rate}})

  defp carrier(plugin, %{estimate: true}), do: {:not_asked, {:carrier, plugin}, :needs_address}
  defp carrier(plugin, %{weight_grams: nil}), do: {:not_asked, {:carrier, plugin}, :no_weight}
  defp carrier(plugin, _request), do: {:ask, {:carrier, plugin}}

  defp carriers(site_id) do
    if Delivery.on?(:live_prices, site_id), do: Plugins.all(Carrier, site_id), else: []
  end

  defp distance(%{local: %{by: :distance}, far: unit}, %{distance: nil, site_id: id} = request),
    do: if(Near.addressed?(request) and measures?(id), do: [{:distance, unit}], else: [])

  defp distance(_not_by_distance, _request), do: []

  defp together([], _request, _limit), do: %{}

  defp together(asked, request, limit) do
    outside!()

    tasks =
      Enum.map(asked, fn one ->
        ask = Messages.in_caller_locale(fn -> ask(one, request) end)
        Task.Supervisor.async_nolink(PluginRun.supervisor(), ask)
      end)

    tasks
    |> Task.yield_many(timeout: limit, on_timeout: :kill_task)
    |> Enum.zip_with(asked, fn {_task, reply}, one -> {one, said(one, reply, request)} end)
    |> Map.new()
  end

  defp outside! do
    if Info.repo(ShippingZone, :mutate).in_transaction?() do
      raise ArgumentError,
            "MishkaCommerce.Delivery asks a plugin: call it before the transaction opens"
    end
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

  defp ask({:distance, unit}, %{site_id: site_id} = request) do
    [plugin | _others] = Plugins.all(Distance, site_id)
    Failure.guarded(plugin, :distance, [request, unit])
  end

  ## What they said

  defp said({:distance, _unit}, {:ok, {:ok, {:ok, far}}}, _request)
       when is_number(far) and far >= 0,
       do: far

  defp said({:distance, _unit}, _unknown_or_failed, _request), do: nil
  defp said(one, {:ok, answer}, request), do: read(one, answer, request)
  defp said(_one, {:exit, _reason}, _request), do: :failed
  defp said(_one, nil, _request), do: :slow

  defp read({:rate, rate}, {:ok, {:ok, %Money{} = price}}, %{currency: currency} = request) do
    case {PayMoney.field(:price, price), to_string(price.currency)} do
      {{:ok, :price, whole}, ^currency} -> checked([of_rate(rate, whole)], request)
      {{:ok, :price, _whole}, _another} -> {:wrong_answer, "currency"}
      _no_price -> {:wrong_answer, "price"}
    end
  end

  defp read({:rate, _rate}, {:ok, :none}, _request), do: :none

  defp read({:carrier, plugin}, {:ok, {:ok, offers}}, request) when is_list(offers) do
    built = Enum.map(offers, &of_carrier(&1, plugin, request))

    case Enum.find(built, &match?({:wrong, _field}, &1)) do
      nil -> checked(built, request)
      {:wrong, field} -> {:wrong_answer, field}
    end
  end

  defp read({:carrier, _plugin}, {:ok, {:error, _sentence}}, _request), do: :refused

  defp read(_one, {:ok, {:needs, what}}, _request) when what in [:postcode, :address],
    do: :needs_address

  defp read(_one, :off, _request), do: :off
  defp read(_one, :error, _request), do: :failed
  defp read(_one, _something_else, _request), do: :wrong_answer

  defp checked(offers, %{currency: currency}) do
    keys = Enum.map(offers, & &1.key)

    cond do
      Enum.any?(offers, &Kinds.beyond?(&1.price, :price, currency)) ->
        {:wrong_answer, "price"}

      Enum.uniq(keys) != keys ->
        {:wrong_answer, "service"}

      Enum.all?(offers, &match?({:ok, _offer}, Answer.Offers.builder(&1))) ->
        offers

      true ->
        :wrong_answer
    end
  end

  defp of_carrier(answered, plugin, %{currency: currency}) when is_map(answered) do
    %{key: key, label: label} = plugin.__contract_values__()
    in_store = String.to_existing_atom(currency)

    case Carrier.Offer.builder(answered) do
      {:ok, %{price: %Money{currency: own}}} when own != in_store ->
        {:wrong, "currency"}

      {:ok, %{service: service} = offer} ->
        offer
        |> Map.take([:name, :takes, :price, :ref, :valid_until, :needs_label, :custom])
        |> Map.merge(%{
          key: "carrier:#{key}:#{service}",
          kind: :carrier,
          carrier: label,
          place: offer.place && Map.from_struct(offer.place)
        })

      {:error, errors} ->
        {:wrong, Carrier.Offer.wrong(errors)}
    end
  end

  defp of_carrier(_no_map, _plugin, _request), do: {:wrong, nil}

  defp found({:own, rate}, _answers, request) do
    case Kinds.price(rate, request) do
      :no_weight -> [left({:rate, rate}, :no_weight)]
      price -> [{:ok, of_rate(rate, price)}]
    end
  end

  defp found({:not_asked, one, why}, _answers, _request), do: [left(one, why)]

  defp found({:ask, one}, answers, %{site_id: site_id}) do
    case Map.fetch!(answers, one) do
      offers when is_list(offers) ->
        Enum.map(offers, &{:ok, &1})

      why ->
        {why, detail} = if is_tuple(why), do: why, else: {why, nil}
        left_out(one, why, site_id)
        [left(one, why, detail)]
    end
  end

  defp left(one, why, detail \\ nil),
    do: {:left_out, %{key: key(one), name: name(one), why: why, detail: detail}}

  defp key({:rate, %{id: id}}), do: "rate:" <> id
  defp key({:carrier, plugin}), do: "carrier:" <> plugin.__contract_values__().key

  defp name({:rate, %{name: name}}), do: name
  defp name({:carrier, plugin}), do: plugin.__contract_values__().label

  defp of_rate(%{id: id, name: name, takes: takes}, price),
    do: %{key: "rate:" <> id, kind: :rate, name: name, takes: takes, price: price}

  ## Near the shop

  defp local(nil, _request), do: []

  defp local(%{smallest: smallest} = local, %{subtotal: cart, site_id: site_id} = request) do
    small? = Amount.compare(cart, smallest) == :lt
    left = %{key: "local", name: gettext("Local delivery")}

    case Near.said(local, request, measures?(site_id)) do
      why when why in [:outside, :not_measured] ->
        [{:left_out, Map.put(left, :why, why)}]

      _near when small? ->
        [{:left_out, Map.merge(left, %{why: :below_smallest, smallest: smallest})}]

      near ->
        offer =
          Map.merge(left, %{
            kind: :local,
            takes: arrives(local.arrives),
            price: local.price,
            needs_label: false
          })

        [{:ok, depends(offer, near)}]
    end
  end

  defp depends(offer, :near), do: offer
  defp depends(offer, unknown), do: Map.put(offer, :depends_on, unknown)

  defp pickup(%{id: id, name: name, ready_in: ready} = point, currency) do
    %{
      key: "pickup:" <> id,
      kind: :pickup,
      name: Localized.plain("default", gettext_noop("Pick up at {$place}"), place: name),
      takes: ready(ready),
      price: Money.zero(currency),
      needs_label: false,
      pickup_point_id: id,
      place: Map.take(point, [:name, :address, :hours])
    }
  end

  @doc "When the store's own delivery arrives, in words."
  @spec arrives(:same | :next | :pick) :: String.t()
  def arrives(:same),
    do: gettext("the same day, for an order before {$time}", time: Localized.time(~T[14:00:00]))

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
