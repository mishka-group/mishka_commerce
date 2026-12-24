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
        lines: [%{quantity: 2, unit: Amount.of("USD", "24.00"), weight_grams: 350}]
      })
      #=> {:ok, %Delivery.Answer{status: :offered, offers: [%{key: "rate:…", name: "Standard", price: Money.new(:USD, "6.00")}, …]}}

  One call for the checkout, the cart, a product's page and "Try a cart" of the seller, so they never disagree. The facts
  are those of `MishkaCommerce.Delivery.Request`; `Request.of_snapshot/3` makes them from a cart's snapshot. A buyer with
  no address yet gives no `country`, and reads an estimate for a buyer at home.

  It writes nothing. It asks the couriers and the plugins, so it runs **before** a transaction opens, and raises inside one when
  there is a plugin to ask. One that is slow or broken is left out, and no price is made up for it.

  ## What was picked: `choose/3`

  The checkout sends the key of an offer and the price the buyer saw. `choose/3` works the whole answer out again, for the
  address and the cart as they are by then:

      case Delivery.choose(facts, key, seen: Amount.of("USD", "6.00")) do
        {:ok, offer} -> freeze(Answer.to_snapshot(offer))
        {:changed, %{offer: offer, sentence: sentence}} -> show_again(offer, sentence)
        {:again, sentence} -> let_them_press_again(sentence)
        {:refuse, sentence} -> back_to_the_delivery_step(sentence)
      end

  Only `:ok` is a price the buyer agreed to. An estimate, and an offer that still depends on a postcode, are refused. A buyer
  who fetches the order needs no address, so a pickup is no estimate.

  ## What a visitor is told: `promise/1`

  How long it takes, whether an order leaves today and how much is missing for a free delivery, each only when the store
  shows it. It is asked for each product page, so what the store set up is kept in memory until it changes
  (`MishkaCommerce.Delivery.Told`).

  ## Telemetry

    * `[:mishka_cms, :commerce_delivery, :offers]`: an answer, `%{count:, duration:}` with `%{site_id:, status:}`;
    * `[:mishka_cms, :commerce_delivery, :left_out]`: a plugin's rate or a courier that gave no price, `%{site_id:, kind:
      :rate | :carrier, why:}`, a reason of `MishkaCommerce.Delivery.Answer`. Never where a parcel goes.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Countries

  alias MishkaCommerce.Delivery.{
    Answer,
    Facts,
    Kinds,
    Places,
    Rates,
    Request,
    ShippingZone,
    Told,
    ZoneCountry
  }

  alias MishkaCommerce.Plugin.Carrier
  alias MishkaCommerce.{Plugins, Settings}

  @switches %{
    pickup: "commerce.delivery.pickup",
    live_prices: "commerce.delivery.live_prices",
    show_takes: "commerce.delivery.show_takes",
    same_day: "commerce.delivery.same_day",
    free_line: "commerce.delivery.free_line",
    slip_with_label: "commerce.delivery.slip_with_label",
    signature: "commerce.delivery.signature",
    signature_from: "commerce.delivery.signature_from",
    quiet_days: "commerce.delivery.quiet_days",
    unseen_days: "commerce.delivery.unseen_days"
  }

  @typedoc "A switch of the store's delivery."
  @type switch ::
          :pickup
          | :live_prices
          | :show_takes
          | :same_day
          | :free_line
          | :slip_with_label
          | :signature

  @typedoc "A number of the store's delivery."
  @type amount :: :signature_from | :quiet_days | :unseen_days

  @doc "The setting a switch or a number of the delivery is kept under."
  @spec key(switch() | amount()) :: String.t()
  def key(switch), do: Map.fetch!(@switches, switch)

  @doc "Whether the store has a switch of its delivery on."
  @spec on?(switch(), String.t()) :: boolean()
  def on?(switch, site_id), do: Settings.get(key(switch), site_id) == true

  @doc "What a cart may choose, and what each costs."
  @spec offers(map(), keyword()) :: {:ok, Answer.t()} | {:error, term()}
  def offers(facts, opts \\ []) do
    with {:ok, request} <- Request.builder(facts),
         do: Rates.offers(request, opts)
  end

  @doc """
  The offer a buyer picked by its `key`, worked out again. `seen:` is the price they saw, and is required, `nil` for who saw none: a price that
  is another one now, higher or lower, is `:changed` with both. `:again` is a courier that did not answer this time, whose offer is not
  gone. The other options are those of `offers/2`.
  """
  @spec choose(map(), String.t(), keyword()) ::
          {:ok, struct()}
          | {:changed, %{offer: struct(), seen: Money.t(), sentence: String.t()}}
          | {:again, String.t()}
          | {:refuse, String.t()}
          | {:error, term()}
  def choose(facts, key, opts) do
    {seen, opts} = Keyword.pop!(opts, :seen)
    with {:ok, answer} <- offers(facts, opts), do: chosen(answer, key, seen)
  end

  defp chosen(answer, key, seen) do
    case Answer.fetch(answer, key) do
      {:ok, %{estimate: true}} ->
        {:refuse, gettext("Say where your order goes first.")}

      {:ok, %{depends_on: nil, price: price} = offer} ->
        if is_nil(seen) or Amount.same?(price, seen),
          do: {:ok, offer},
          else: {:changed, %{offer: offer, seen: seen, sentence: changed(offer, seen)}}

      {:ok, _depends} ->
        {:refuse, gettext("Write your postcode first: this delivery goes by it.")}

      :error ->
        answer |> Answer.missing(key) |> gone(answer)
    end
  end

  defp changed(%{name: name, price: price}, seen) do
    gettext("{$delivery} costs {$now} now. It was {$before} when you picked it.",
      delivery: name,
      now: Kinds.amount(price),
      before: Kinds.amount(seen)
    )
  end

  defp gone(%{why: why, name: name}, _answer) when why in [:slow, :failed] do
    {:again,
     gettext("{$delivery} did not answer in time. Try again, or pick another way.",
       delivery: name
     )}
  end

  defp gone(%{why: :outside}, _answer),
    do: {:refuse, gettext("Your address is outside the area of this delivery. Pick another way.")}

  defp gone(%{why: :needs_address}, _answer),
    do: {:refuse, gettext("Write your whole address first: this delivery goes by it.")}

  defp gone(_not_offered, %{status: :offered}) do
    {:refuse,
     gettext("This way of delivery is not offered for your order any more. Pick another one.")}
  end

  defp gone(_not_offered, answer), do: {:refuse, why_none(answer)}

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
  sends the same day, and for a cart of `subtotal` how much is `missing` for a free delivery. Each is nil
  when the store does not show it, or has nothing to say.

      Delivery.promise(%{site_id: site_id, subtotal: Amount.of("USD", 64)})
  """
  @spec promise(%{:site_id => String.t(), optional(:subtotal) => Money.t()}) :: %{
          takes: String.t() | nil,
          today?: boolean(),
          free_from: Money.t() | nil,
          missing: Money.t() | nil
        }
  def promise(%{site_id: site_id} = asked) do
    %{takes: takes, free: free} = Told.of(site_id, fn -> told(home_zone(site_id)) end)
    free = if on?(:free_line, site_id), do: free

    %{
      takes: if(on?(:show_takes, site_id), do: takes),
      today?: on?(:same_day, site_id),
      free_from: free,
      missing: free && missing(free, asked[:subtotal])
    }
  end

  defp missing(free, nil), do: free

  defp missing(free, cart),
    do: Enum.max([Money.sub!(free, cart), Money.zero(free)], Amount)

  defp told(zone), do: %{takes: takes(zone), free: free_from(zone)}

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
  @spec free_from(ShippingZone.t() | nil) :: Money.t() | nil
  def free_from(%{paused: false, rates: rates}) do
    rates
    |> Enum.filter(&(&1.offered and costs?(&1)))
    |> Enum.map(&Kinds.free_from/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.min(Amount, fn -> nil end)
  end

  def free_from(_no_zone_or_paused), do: nil

  defp costs?(%{kind: "standard", price: price} = rate),
    do: Money.positive?(price) or Kinds.by_weight?(rate)

  defp costs?(%{kind: kind}), do: kind in Kinds.built_in()

  @doc """
  Whether a buyer at home can pick a delivery: the check of a store that is about to open. `:missing` keeps every buyer from the
  checkout. `:unweighed` keeps those who buy one of its products from the prices that go by the weight.
  """
  @spec ready(String.t()) ::
          :ok | {:missing, :no_zone | :zone_paused | :no_rate} | {:unweighed, unweighed()}
  def ready(site_id) do
    case home_zone(site_id) do
      nil -> {:missing, :no_zone}
      %{paused: true} -> {:missing, :zone_paused}
      %{rates: []} -> {:missing, :no_rate}
      %{rates: rates} -> weighed(rates, site_id)
    end
  end

  defp weighed(rates, site_id) do
    if by_weight?(rates, site_id) do
      case unweighed(site_id) do
        %{count: 0} -> :ok
        found -> {:unweighed, found}
      end
    else
      :ok
    end
  end

  @doc "Whether one of the prices goes by the weight of a parcel: a rate on offer that says so, or a courier that is asked live."
  @spec by_weight?([struct()], String.t()) :: boolean()
  def by_weight?(rates, site_id) do
    Enum.any?(rates, &(&1.offered and Kinds.by_weight?(&1))) or
      (on?(:live_prices, site_id) and Plugins.all(Carrier, site_id) != [])
  end

  @typedoc "The products on sale that go in a parcel and have no weight: how many, and the first by name."
  @type unweighed :: %{count: non_neg_integer(), products: [%{id: String.t(), name: String.t()}]}

  @unweighed 3

  @doc "What a price by weight and a courier cannot be asked about, for the seller to put right. Only of the kind every store has: a plugin's own kind may be a file."
  @spec unweighed(String.t()) :: unweighed()
  def unweighed(site_id) do
    [main | _others] = Languages.site(site_id)

    %{results: products, count: count} =
      Product
      |> Ash.Query.filter(
        status == :live and kind == ^Catalogue.Kinds.physical() and
          exists(variants, active and is_nil(weight_grams))
      )
      |> Ash.Query.load(name_in: %{language: main})
      |> Ash.Query.sort(:id)
      |> Ash.read!(
        tenant: site_id,
        authorize?: false,
        page: [limit: @unweighed, count: true]
      )

    %{count: count, products: Enum.map(products, &%{id: &1.id, name: &1.name_in})}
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
