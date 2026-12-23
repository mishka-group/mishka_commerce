# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.Moves do
  @moduledoc """
  What a press does to a zone, a rate, a pickup place or a box, on Shipping and on the page of a zone alike, with the words of
  the toast and what takes it back:

      case Moves.run("rate_withhold", id, scope) do
        {:ok, words, undo} -> Toast.push(socket, :ok, words, undo: undo)
        {:error, words} -> Toast.push(socket, :error, words)
      end

  `scope` is who acts and in which store (`MishkaCommerce.Helpers.Reader`). What is moved is read again first, so a press on a
  page that is behind acts on what is there. The policies and the rules of the resources decide; this only words them.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.{Box, LocalDelivery, PickupPoint, ShippingRate, ShippingZone}
  alias MishkaCommerceWeb.FieldTypes.Countries
  alias MishkaCommerceWeb.Parts.Delivery.Words
  alias MishkaCommerceWeb.Shared.Refusal

  @moves %{
    "rate_offer" => {ShippingRate, &MishkaCommerce.offer_shipping_rate/2},
    "rate_withhold" => {ShippingRate, &MishkaCommerce.withhold_shipping_rate/2},
    "rate_first" => {ShippingRate, &MishkaCommerce.put_shipping_rate_first/2},
    "rate_remove" => {ShippingRate, &MishkaCommerce.remove_shipping_rate/2},
    "zone_pause" => {ShippingZone, &MishkaCommerce.pause_shipping_zone/2},
    "zone_resume" => {ShippingZone, &MishkaCommerce.resume_shipping_zone/2},
    "zone_remove" => {ShippingZone, &MishkaCommerce.remove_shipping_zone/2},
    "local_withhold" => {LocalDelivery, &MishkaCommerce.withhold_local_delivery/2},
    "place_remove" => {PickupPoint, &MishkaCommerce.remove_pickup_point/2},
    "box_usual" => {Box, &MishkaCommerce.make_box_usual/2},
    "box_remove" => {Box, &MishkaCommerce.remove_box/2}
  }

  @restores %{
    ShippingRate => &MishkaCommerce.restore_shipping_rate/2,
    ShippingZone => &MishkaCommerce.restore_shipping_zone/2,
    PickupPoint => &MishkaCommerce.restore_pickup_point/2,
    Box => &MishkaCommerce.restore_box/2
  }

  @saves %{
    ShippingRate => &MishkaCommerce.update_shipping_rate/3,
    ShippingZone => &MishkaCommerce.rename_shipping_zone/3,
    LocalDelivery => &MishkaCommerce.update_local_delivery/3
  }

  @typedoc "What takes a move back, for `take_back/2`."
  @type undo :: {atom(), String.t(), term()} | nil

  @type done :: {:ok, String.t(), undo()} | {:error, String.t()}

  @doc "The moves there are."
  @spec moves() :: [String.t()]
  def moves, do: Map.keys(@moves)

  @doc "The row of `resource` as it is now, or nil when it is deleted, or was never of this store."
  @spec find(module(), String.t() | nil, keyword()) :: struct() | nil
  def find(resource, id, scope) do
    case any(resource, id, scope) do
      %{removed_at: %DateTime{}} -> nil
      row -> row
    end
  end

  defp any(resource, id, scope) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         {:ok, row} <- Ash.get(resource, id, [not_found_error?: false] ++ scope) do
      row
    else
      _not_theirs -> nil
    end
  end

  @doc "Runs `move` on the row `id`."
  @spec run(String.t(), String.t(), keyword()) :: done()
  def run(move, id, scope) do
    {resource, run} = Map.fetch!(@moves, move)

    case find(resource, id, scope) do
      nil ->
        {:error, gone()}

      row ->
        undo = undo(move, row, scope)

        case run.(row, scope) do
          {:ok, _moved} -> {:ok, said(move, row), undo}
          {:error, error} -> {:error, Refusal.sentence(error)}
        end
    end
  end

  defp gone, do: gettext("This is gone. Somebody deleted it meanwhile.")

  defp undo("rate_offer", %{id: id}, _scope), do: {:move, id, "rate_withhold"}
  defp undo("rate_withhold", %{id: id}, _scope), do: {:move, id, "rate_offer"}
  defp undo("rate_first", %{id: id, position: place}, _scope), do: {:place, id, place}
  defp undo("zone_pause", %{id: id}, _scope), do: {:move, id, "zone_resume"}
  defp undo("zone_resume", %{id: id}, _scope), do: {:move, id, "zone_pause"}

  defp undo("local_withhold", _local, _scope), do: nil

  defp undo("box_usual", _box, scope) do
    case MishkaCommerce.list_boxes!([query: [filter: [usual: true]]] ++ scope) do
      [%{id: id}] -> {:move, id, "box_usual"}
      _there_was_none -> nil
    end
  end

  defp undo(_remove, %resource{id: id}, _scope), do: {:restore, id, resource}

  defp said("rate_offer", %{name: name}),
    do: gettext("{$rate} is offered at the checkout again.", rate: name)

  defp said("rate_withhold", %{name: name}),
    do: gettext("{$rate} is no longer offered at the checkout.", rate: name)

  defp said("rate_first", %{name: name}),
    do: gettext("{$rate} is first now, and picked for the buyer.", rate: name)

  defp said("zone_pause", %{name: name}), do: gettext("{$zone} is paused.", zone: name)
  defp said("zone_resume", %{name: name}), do: gettext("{$zone} delivers again.", zone: name)

  defp said("local_withhold", _local), do: gettext("Local delivery is no longer offered.")

  defp said("place_remove", %{name: name}),
    do: gettext("{$place} is no pickup place any more.", place: name)

  defp said("box_usual", %{name: name}), do: gettext("{$box} is the usual box now.", box: name)
  defp said(_remove, %{name: name}), do: gettext("{$name} is deleted.", name: name)

  @doc "Takes the country `code` into the zone, or out of it."
  @spec country(struct(), String.t(), boolean(), keyword()) :: done()
  def country(%{id: id, name: name, site_id: site_id} = zone, code, in?, scope) do
    from = Delivery.held(site_id)[code]
    words = [country: Countries.name(code), zone: name]

    case moved(zone, code, in?, scope) do
      {:error, error} ->
        {:error, Refusal.sentence(error)}

      {:ok, _zone} when not in? ->
        {:ok, gettext("{$country} is out of {$zone}. It is in no zone now.", words),
         {:country, id, {code, true}}}

      {:ok, _zone} when is_nil(from) ->
        {:ok, gettext("{$country} is added to {$zone}.", words), {:country, id, {code, false}}}

      {:ok, _zone} ->
        {:ok, gettext("{$country} moved from {$from} to {$zone}.", [from: from.name] ++ words),
         {:country, from.id, {code, true}}}
    end
  end

  defp moved(zone, code, true, scope), do: MishkaCommerce.take_country_in(zone, code, scope)
  defp moved(zone, code, false, scope), do: MishkaCommerce.let_country_out(zone, code, scope)

  @doc """
  What brings the facts `names` of `row` back after a form was saved over them as `saved`. It counts for that save alone: once
  somebody saved again, it is refused rather than undo theirs too.
  """
  @spec before(struct(), [atom()], struct()) :: undo()
  def before(%resource{id: id} = row, names, %{version: version}),
    do: {:facts, id, {resource, Map.take(row, names), version}}

  @doc "Takes a move back. A zone that comes back without one of its countries says so."
  @spec take_back(undo(), keyword()) :: :ok | {:ok, String.t()} | {:error, String.t()}
  def take_back({:move, id, move}, scope) do
    with {:ok, _words, _undo} <- run(move, id, scope), do: :ok
  end

  def take_back({:country, id, {code, in?}}, scope) do
    case find(ShippingZone, id, scope) do
      nil -> {:error, gone()}
      zone -> with {:ok, _words, _undo} <- country(zone, code, in?, scope), do: :ok
    end
  end

  def take_back({:place, id, place}, scope) do
    back(
      ShippingRate,
      id,
      scope,
      &MishkaCommerce.put_shipping_rate_back(&1, %{position: place}, &2)
    )
  end

  def take_back({:facts, id, {resource, facts, version}}, scope) do
    save = Map.fetch!(@saves, resource)

    case any(resource, id, scope) do
      %{version: ^version} = row ->
        row |> save.(facts, scope) |> said_back()

      nil ->
        {:error, gone()}

      _saved_again ->
        {:error, gettext("Somebody changed it after you, so it stays as it is now.")}
    end
  end

  def take_back({:restore, id, resource}, scope),
    do: back(resource, id, scope, Map.fetch!(@restores, resource))

  defp back(resource, id, scope, change) do
    case any(resource, id, scope) do
      nil -> {:error, gone()}
      row -> row |> change.(scope) |> said_back()
    end
  end

  defp said_back({:ok, %{name: name, __metadata__: %{stayed_away: [_ | _] = codes}}}) do
    {:ok,
     gettext("{$zone} is back, without {$countries}: another zone has it now.",
       zone: name,
       countries: codes |> Enum.map(&Countries.name/1) |> Localized.list()
     )}
  end

  defp said_back({:ok, _back}), do: :ok
  defp said_back({:error, error}), do: {:error, Refusal.sentence(error)}

  @doc "What is said of a rate that was just made."
  @spec made(map(), map()) :: String.t()
  def made(%{name: name}, %{paused: true, name: zone}) do
    gettext(
      "{$rate} is made. {$zone} is paused, so buyers see it once the zone delivers again.",
      rate: name,
      zone: zone
    )
  end

  def made(%{name: name}, _zone),
    do: gettext("{$rate} is offered at the checkout now.", rate: name)

  @doc "What is asked before a rate is deleted. The last one on offer says what that means."
  @spec ask_rate(map(), map()) :: keyword()
  def ask_rate(%{name: name, offered: offered?}, %{
        name: zone,
        offered_count: count,
        paused: paused?
      }) do
    body =
      gettext("Buyers in {$zone} cannot pick it any more. Orders that used it keep it.",
        zone: zone
      )

    alone =
      gettext(
        "It is the only rate on offer in the zone: without one, nobody there can check out."
      )

    [
      title: gettext("Delete {$rate}?", rate: name),
      body: if(offered? and count == 1 and not paused?, do: body <> " " <> alone, else: body),
      tone: :danger,
      confirm_label: gettext("Delete")
    ]
  end

  @doc "What is asked before a pickup place is removed."
  @spec ask_place(map()) :: keyword()
  def ask_place(%{name: name}) do
    [
      title: gettext("Remove {$place}?", place: name),
      body:
        gettext(
          "Buyers cannot pick it at the checkout any more. An order that already waits there is still handed over."
        ),
      tone: :danger,
      confirm_label: gettext("Remove")
    ]
  end

  @doc "What is asked before a zone is paused. `near?` is whether pickup or the store's own delivery is offered to its buyers."
  @spec ask_pause(map(), boolean()) :: keyword()
  def ask_pause(%{name: name, countries: countries}, near?) do
    [
      title: gettext("Pause {$zone}?", zone: name),
      body: paused(near?, Words.named(countries)),
      tone: :warn,
      confirm_label: gettext("Pause")
    ]
  end

  defp paused(true, countries) do
    gettext(
      "Buyers in {$countries} are offered none of its rates and no courier for now. What you do without a courier goes on. Orders that are placed still go out.",
      countries: countries
    )
  end

  defp paused(false, countries) do
    gettext(
      "Buyers in {$countries} are told that the store does not deliver there for now. Orders that are placed still go out.",
      countries: countries
    )
  end

  @doc "What is asked before a zone is deleted, with all that goes with it."
  @spec ask_remove(map()) :: keyword()
  def ask_remove(%{name: name, countries: countries, rates: rates}) do
    [
      title: gettext("Delete {$zone}?", zone: name),
      body:
        Enum.join(
          [
            gettext(
              "Buyers in {$countries} cannot check out any more, since a country with no zone gets no delivery.",
              countries: Words.named(countries)
            ),
            gettext("It goes with its {$rates}. Orders that are placed are not touched.",
              rates: Words.rates(length(rates))
            ),
            gettext("You go back to Shipping, where Undo brings the zone back.")
          ],
          " "
        ),
      tone: :danger,
      confirm_label: gettext("Delete the zone")
    ]
  end
end
