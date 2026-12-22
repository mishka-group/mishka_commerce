# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery do
  @moduledoc """
  What the rest of Commerce asks about the delivery.

  ## What a cart may choose: `offers/2`

      Delivery.offers(%{
        site_id: site_id,
        country: "US",
        postcode: "97201",
        lines: [%{quantity: 2, unit_minor: 2400, weight_grams: 350}]
      })
      #=> {:ok, %Delivery.Answer{status: :offered, offers: [%{key: "rate:…", name: "Standard", price_minor: 600}, …]}}

  One call for the checkout, the cart, a product's page and "Try a cart" of the seller, so they never disagree. The facts
  are those of `MishkaCommerce.Delivery.Request`; `Request.of_snapshot/3` makes them from a cart's snapshot. A buyer with
  no address yet gives no `country`, and reads an estimate for a buyer at home.

  It writes nothing. It asks the couriers and the plugins, so it runs **before** a transaction opens. One that is slow or
  broken is left out, and no price is made up for it.

  ## What was picked: `choose/3`

  The checkout sends the key of an offer. `choose/3` works the whole answer out again, for the address and the cart as they
  are by then, and answers the offer or a sentence. `Delivery.Answer.to_snapshot/1` is what the cart keeps of it. Whoever
  places the order compares the price with the one the buyer saw.

  ## What a visitor is told: `promise/2`

  How long it takes, whether an order leaves today and how much is missing for a free delivery, each only when the store
  shows it.

  ## Telemetry

    * `[:mishka_cms, :commerce_delivery, :offers]`: an answer, `%{count:, duration:}` with `%{site_id:, status:}`;
    * `[:mishka_cms, :commerce_delivery, :left_out]`: a plugin's rate or a courier that gave no price, `%{site_id:, kind:
      :rate | :carrier, why:}`, a reason of `MishkaCommerce.Delivery.Answer`. Never where a parcel goes.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Delivery.{
    Answer,
    Facts,
    Kinds,
    Places,
    Rates,
    Request,
    ShippingZone,
    ZoneCountry
  }

  alias MishkaCommerce.Settings
  alias MishkaCommerceWeb.FieldTypes.Countries

  @switches %{
    pickup: "commerce.delivery.pickup",
    live_prices: "commerce.delivery.live_prices",
    show_takes: "commerce.delivery.show_takes",
    same_day: "commerce.delivery.same_day",
    free_line: "commerce.delivery.free_line"
  }

  @typedoc "A switch of the store's delivery."
  @type switch :: :pickup | :live_prices | :show_takes | :same_day | :free_line

  @doc "The setting a switch of the delivery is kept under."
  @spec key(switch()) :: String.t()
  def key(switch), do: Map.fetch!(@switches, switch)

  @doc "Whether the store has a switch of its delivery on."
  @spec on?(switch(), String.t()) :: boolean()
  def on?(switch, site_id), do: Settings.get(key(switch), site_id) == true

  @doc "What a cart may choose, and what each costs."
  @spec offers(map(), keyword()) :: {:ok, Answer.t()} | {:error, term()}
  def offers(facts, opts \\ []) do
    with {:ok, request} <- Request.new(facts), do: Rates.offers(request, opts)
  end

  @doc "The offer a buyer picked by its `key`, worked out again, or a sentence that says it is gone."
  @spec choose(map(), String.t(), keyword()) ::
          {:ok, struct()} | {:refuse, String.t()} | {:error, term()}
  def choose(facts, key, opts \\ []) do
    with {:ok, answer} <- offers(facts, opts), do: chosen(Answer.fetch(answer, key), answer)
  end

  defp chosen({:ok, offer}, _answer), do: {:ok, offer}

  defp chosen(:error, %{status: :offered}) do
    {:refuse,
     gettext("This way of delivery is not offered for your order any more. Pick another one.")}
  end

  defp chosen(:error, answer), do: {:refuse, why_none(answer)}

  @doc "What a buyer reads when there is nothing to choose."
  @spec why_none(Answer.t()) :: String.t()
  def why_none(%{status: :nothing_to_send}), do: gettext("Nothing in this cart needs a delivery.")

  def why_none(%{status: :no_rate}),
    do: gettext("We have no delivery for this cart at the moment.")

  def why_none(%{country: nil}), do: gettext("We do not deliver there yet.")

  def why_none(%{country: country}),
    do: gettext("We do not deliver to {$country} yet.", country: Countries.name(country))

  @doc """
  What a visitor may be told before there is an address: `takes` of the first rate at home, `today?` for a store that
  sends the same day, and for a cart of `subtotal_minor` how much is `missing_minor` for a free delivery. Each is nil
  when the store does not show it, or has nothing to say.
  """
  @spec promise(String.t(), non_neg_integer()) :: %{
          takes: String.t() | nil,
          today?: boolean(),
          free_from_minor: pos_integer() | nil,
          missing_minor: non_neg_integer() | nil
        }
  def promise(site_id, subtotal_minor \\ 0) do
    zone = home_zone(site_id)
    free = if on?(:free_line, site_id), do: free_from(zone)

    %{
      takes: if(on?(:show_takes, site_id), do: takes(zone)),
      today?: on?(:same_day, site_id),
      free_from_minor: free,
      missing_minor: free && max(0, free - subtotal_minor)
    }
  end

  defp takes(%{paused: false, rates: [%{takes: takes} | _]}), do: takes
  defp takes(_nothing_offered), do: nil

  @doc "The zone a buyer at home is in, with its rates on offer."
  @spec home_zone(String.t()) :: ShippingZone.t() | nil
  def home_zone(site_id), do: site_id |> home() |> Facts.zone(site_id)

  @doc "The country the store is in, nil while nobody said it. Pickup and the store's own delivery are for buyers there."
  @spec home(String.t()) :: String.t() | nil
  def home(site_id) do
    case MishkaCommerce.store_profile(
           tenant: site_id,
           authorize?: false,
           not_found_error?: false
         ) do
      {:ok, %{home_country: home}} -> home
      _no_store -> nil
    end
  end

  @doc "From which cart on the delivery at home is free, the lowest of the rates that cost something. nil for never."
  @spec free_from(ShippingZone.t() | nil) :: pos_integer() | nil
  def free_from(%{paused: false, rates: rates}) do
    rates
    |> Enum.filter(&(&1.offered and &1.free_from_minor > 0 and costs?(&1)))
    |> Enum.map(& &1.free_from_minor)
    |> Enum.min(fn -> nil end)
  end

  def free_from(_no_zone_or_paused), do: nil

  defp costs?(%{kind: "standard"} = rate), do: rate.price_minor + rate.per_kg_minor > 0
  defp costs?(%{kind: kind}), do: kind in Kinds.built_in()

  @doc """
  Whether a buyer at home can pick a delivery: the check of a store that is about to open. `:no_zone` and `:no_rate` say what is
  missing.
  """
  @spec ready(String.t()) :: :ok | {:missing, :no_zone | :no_rate}
  def ready(site_id) do
    case home_zone(site_id) do
      %{paused: false, rates: [_rate | _]} -> :ok
      %{paused: false} -> {:missing, :no_rate}
      _no_zone -> {:missing, :no_zone}
    end
  end

  @doc "The countries that are in no zone of the store, by code. None when a zone has every other country."
  @spec uncovered(String.t()) :: [String.t()]
  def uncovered(site_id) do
    held = held(site_id)
    if Map.has_key?(held, Places.rest()), do: [], else: Countries.codes() -- Map.keys(held)
  end

  @doc "The zone each country of the store is in, by the country's code."
  @spec held(String.t()) :: %{String.t() => ShippingZone.t()}
  def held(site_id) do
    ZoneCountry
    |> Ash.Query.filter(live)
    |> Ash.Query.load(:zone)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Map.new(&{&1.country, &1.zone})
  end
end
