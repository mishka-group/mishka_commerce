# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Places do
  @moduledoc """
  The address of a checkout: which fields a country has, in which order its people write them, which of them a parcel needs, and what was
  typed made plain. A country nobody described asks for a street and a city, and takes a postcode without asking for one, so no buyer is
  stopped by a field their country does not have.

  An address is never refused for how it looks but where a country's postcode has one shape: a courier reads more than any rule does.

  The words are keys of the shop's own (`MishkaCommerce.Carts.Words`): "ZIP code" in the United States is "Postcode" in Spain.
  """

  require Ash.Query

  alias Localize.Territory.Subdivision
  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Buyers.Address
  alias MishkaCommerce.Carts.{Cart, Words}
  alias MishkaCommerce.{Countries, Delivery}
  alias MishkaCommerce.Delivery.ZoneCountry
  alias MishkaCommerce.Helpers.Shapes

  @part %{pickup: [:name], pickup_tax: [:name, :postcode], tax: [:postcode]}
  @names [:country, :name, :company, :line1, :line2, :city, :region, :postcode]
  @longest %{name: 60, company: 200, line1: 120, line2: 120, city: 80, region: 80, postcode: 16}
  @texts Map.new(@names, &{Atom.to_string(&1), &1})

  @usual [:name, :line1, :line2, :postcode, :city]
  @city_first [:name, :line1, :line2, :city, :region, :postcode]
  @large_to_small [:name, :postcode, :region, :city, :line1, :line2]

  @postcode_needed ~w(AT AU BE BG BR CA CH CN CY CZ DE DK EE ES FI FR GB GR HR HU IN IS IT JP KR LI LT LU LV MC MT MX) ++
                     ~w(MY NL NO NZ PL PT RO RS RU SE SG SI SK SM TH TR TW UA US)
  @no_postcode ~w(AE AG AO BF BI BJ BS BW BZ CD CF CG CI CM DJ DM ER GA GD GH GM GN GQ GY HK JM KI KM KN KP LC ML MO MR) ++
                 ~w(MW NR NU QA RW SB SC SL SR ST SY TD TF TG TK TL TO TV UG VU YE ZW)

  @order Map.new(~w(US CA AU BR IN MX ID MY TH AE NG CO CL AR PE EG), &{&1, @city_first})
         |> Map.merge(Map.new(~w(JP CN KR TW), &{&1, @large_to_small}))
         |> Map.merge(%{
           "GB" => [:name, :line1, :line2, :city, :postcode],
           "IE" => [:name, :line1, :line2, :city, :region, :postcode],
           "IT" => @usual ++ [:region],
           "ES" => @usual ++ [:region],
           "IR" => [:name, :region, :city, :line1, :line2, :postcode]
         })
  @region_needed ~w(US CA AU BR IN MX JP CN AE)
  @region_words %{
    "US" => :state,
    "AU" => :state,
    "BR" => :state,
    "IN" => :state,
    "MX" => :state,
    "MY" => :state,
    "NG" => :state,
    "CA" => :province,
    "IT" => :province,
    "ES" => :province,
    "CN" => :province,
    "IR" => :province,
    "TH" => :province,
    "ID" => :province,
    "JP" => :prefecture,
    "AE" => :emirate,
    "IE" => :county
  }
  @postcode_words %{"US" => :zip, "IN" => :pin, "IE" => :eircode}
  @chosen ~w(US CA AU)

  @shapes %{
    "US" => ~r/^\d{5}(-?\d{4})?$/,
    "CA" => ~r/^[A-Z]\d[A-Z] ?\d[A-Z]\d$/i,
    "DE" => ~r/^\d{5}$/,
    "FR" => ~r/^\d{5}$/,
    "ES" => ~r/^\d{5}$/,
    "IT" => ~r/^\d{5}$/,
    "AU" => ~r/^\d{4}$/,
    "AT" => ~r/^\d{4}$/,
    "BE" => ~r/^\d{4}$/,
    "CH" => ~r/^\d{4}$/,
    "DK" => ~r/^\d{4}$/,
    "JP" => ~r/^\d{3}-?\d{4}$/,
    "IN" => ~r/^\d{3} ?\d{3}$/
  }

  @browser %{
    name: "shipping name",
    company: "shipping organization",
    line1: "shipping address-line1",
    line2: "shipping address-line2",
    city: "shipping address-level2",
    region: "shipping address-level1",
    postcode: "shipping postal-code"
  }

  @typedoc "What an address is asked for: a parcel, who comes for a pickup, that and the tax of it, or the tax of what is never sent."
  @type kind :: :parcel | :pickup | :pickup_tax | :tax

  @typedoc "A field of the form: its `:name`, `:label`, whether it is `:needed`, the browser's own name for it and what there is to choose."
  @type field :: %{
          name: atom(),
          label: String.t(),
          needed: boolean(),
          autocomplete: String.t(),
          longest: pos_integer(),
          choices: [{String.t(), String.t()}]
        }

  @doc "What the cart says of where it goes, by the names of its fields. `%{}` for none."
  @spec written(Cart.t()) :: map()
  def written(%{ship_to: place}), do: Shapes.to_atoms(place)

  @doc """
  Where a thing is picked up, for the tax of it: the country of the store, and the postcode that stands in the address the store wrote
  of the place, where the postcodes of the country have one shape. With no place the country alone.
  """
  @spec of_pickup(String.t(), map() | nil) :: map()
  def of_pickup(site_id, point) do
    case Delivery.home(site_id) do
      nil ->
        %{}

      country ->
        filled(%{country: country, postcode: postcode_in(point && point.address, country)})
    end
  end

  defp postcode_in("" <> address, country) do
    shape = @shapes[country]
    words = address |> String.upcase() |> String.split(~r/[\s,;]+/u, trim: true) |> Enum.reverse()
    pairs = Enum.zip_with(Enum.drop(words, 1), words, &(&1 <> " " <> &2))
    if shape, do: Enum.find(pairs ++ words, &(&1 =~ shape))
  end

  defp postcode_in(_no_address, _country), do: nil

  @doc "Whether a tax can be counted for a place: its country, and its postcode where every address has one."
  @spec enough_for_tax?(map() | nil) :: boolean()
  def enough_for_tax?(%{country: "" <> country} = place),
    do: country not in @postcode_needed or right?(:postcode, place[:postcode], country)

  def enough_for_tax?(_nowhere), do: false

  @doc "The place with the names a tax service reads (`MishkaCommerce.Pay.Tax.calculate/3`)."
  @spec as_taxed(map()) :: map()
  def as_taxed(place) do
    %{
      country: place[:country],
      postal_code: place[:postcode],
      state: place[:region],
      city: place[:city],
      line1: place[:line1]
    }
    |> Map.reject(fn {_name, value} -> is_nil(value) end)
  end

  @doc "The fields of an address in `country`, in its order. For a pickup it is the name of who comes, and for a tax what that needs."
  @spec fields(String.t() | nil, kind()) :: [field()]
  def fields(country, kind) when is_map_key(@part, kind) do
    for %{name: name} = field <- fields(country, :parcel), name in @part[kind], do: field
  end

  def fields(country, :parcel) do
    order = Map.get(@order, country, @usual)

    for name <- order, name != :postcode or country not in @no_postcode do
      %{
        name: name,
        label: Words.said(label(name, country)),
        needed: needed?(name, country),
        autocomplete: @browser[name],
        longest: @longest[name],
        choices: choices(name, country)
      }
    end
  end

  defp needed?(:line2, _country), do: false
  defp needed?(:region, country), do: country in @region_needed
  defp needed?(:postcode, country), do: country in @postcode_needed
  defp needed?(_name, _country), do: true

  defp label(:region, country), do: Map.get(@region_words, country, :region)
  defp label(:postcode, country), do: Map.get(@postcode_words, country, :postcode)
  defp label(name, _country), do: name

  defp choices(:region, country) when country in @chosen do
    {:ok, codes} = Subdivision.for_territory(country)

    codes
    |> Enum.map(fn code ->
      short = code |> to_string() |> String.slice(2..-1//1) |> String.upcase()

      case Subdivision.display_name(code) do
        {:ok, name} -> {name, short}
        {:error, _no_words} -> {short, short}
      end
    end)
    |> Localized.sort_by(&elem(&1, 0))
  end

  defp choices(_name, _country), do: []

  @doc """
  The countries a buyer may pick, `{name, code}` by name: those the store delivers to, or every one when nothing is sent, or one zone is
  for the rest of the world. The store's own is added while it hands orders over at a place of its own.
  """
  @spec countries(String.t(), :parcel | :tax) :: [{String.t(), String.t()}]
  def countries(_site_id, :tax), do: Countries.choices()

  def countries(site_id, :parcel) do
    sent = sent_to(site_id)

    if Delivery.Places.rest() in sent do
      Countries.choices()
    else
      codes = Enum.uniq(List.wrap(Delivery.home(site_id)) ++ sent)

      codes |> Enum.map(&{Countries.name(&1), &1}) |> Localized.sort_by(&elem(&1, 0))
    end
  end

  defp sent_to(site_id) do
    ZoneCountry
    |> Ash.Query.filter(live and not zone.paused)
    |> Ash.Query.select([:country])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(& &1.country)
  end

  @doc """
  What was typed, by name, made plain: the spaces around it gone, the wide letters of a Japanese keyboard and the digits of Arabic and
  Persian ones as a courier's system reads them, and what is longer than its field cut. What a country has no field for is left out.
  """
  @spec plain(map(), map()) :: map()
  def plain(typed, before) do
    said =
      for {text, value} <- typed,
          name = @texts[text],
          name != nil and is_binary(value),
          into: %{},
          do: {name, tidy(name, value)}

    place = Map.merge(before, said)
    country = place[:country]

    if country == before[:country],
      do: filled(place),
      else: place |> Map.drop([:region]) |> Map.merge(Map.take(said, [:region])) |> filled()
  end

  defp filled(place), do: Map.reject(place, fn {_name, value} -> value in [nil, ""] end)

  defp tidy(:country, value) do
    case Countries.valid(:country, value) do
      {:ok, :country, code} -> code
      {:error, :country, _message} -> nil
    end
  end

  defp tidy(:postcode, value), do: value |> Words.typed(@longest.postcode) |> String.upcase()
  defp tidy(name, value), do: Words.typed(value, @longest[name])

  @doc "What is wrong with an address, a sentence for each field by its name. `:typed` looks at what is written alone, `:all` at what lacks too."
  @spec wrong(map(), kind(), :typed | :all) :: %{atom() => String.t()}
  def wrong(place, kind, how) when kind != :pickup and not is_map_key(place, :country),
    do: if(how == :all, do: %{country: Words.said(:pick_country)}, else: %{})

  def wrong(place, kind, how) do
    country = place[:country]

    for %{name: name, needed: needed?} <- fields(country, kind),
        message = message(name, place[name], country, needed? and how == :all),
        into: %{},
        do: {name, message}
  end

  defp message(_name, nil, _country, true), do: Words.said(:needed)
  defp message(_name, nil, _country, false), do: nil

  defp message(name, value, country, _needed?),
    do: if(right?(name, value, country), do: nil, else: Words.said(:check_postcode))

  defp right?(_name, nil, _country), do: false

  defp right?(:postcode, value, country) do
    shape = @shapes[country]
    shape == nil or value =~ shape
  end

  defp right?(_name, _value, _country), do: true

  @doc "The address a buyer with an account keeps for what is sent to them, or nil."
  @spec known(struct() | nil) :: map() | nil
  def known(nil), do: nil

  def known(%{id: id, site_id: site_id}) do
    Address
    |> Ash.Query.filter(customer_id == ^id and default_ship)
    |> Ash.Query.limit(1)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      nil -> nil
      address -> address |> Map.take(@names) |> filled()
    end
  end
end
