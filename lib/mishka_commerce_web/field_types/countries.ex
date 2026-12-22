# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.Countries do
  @moduledoc """
  The countries of a zone, a tax rule or a store: every country as a card to tick, found by typing or by its
  part of the world. The field is a list of ISO 3166 codes (`["DE", "AT"]`).

      field :countries, MishkaCommerceWeb.FieldTypes.Countries do
        options fn state -> [home: "DE", notes: MyZones.notes(state), rest: true] end
      end

  `options` is a keyword list, each of them optional:

    * `:notes` - what stands under a country, by its code: the zone it is in now (`%{"FR" => "In Europe"}`)
    * `:home` - the store's own country, marked "Home country" and shown first
    * `:only` - the codes to choose from, in place of all of them
    * `:rest` - `true` to offer "The rest of the world", which is `"*"` in the list

  Names are in the reader's language and sorted by it. A code that is no country is not taken.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerceWeb.FieldTypes.Options
  alias MishkaCommerceWeb.UIAdapter

  @rest "*"
  @not_countries ~w(AC AQ BV CP CQ DG EA HM IC TA)a

  leaves = fn leaves, code ->
    case Localize.Territory.children(code) do
      {:ok, children} -> Enum.flat_map(children, &leaves.(leaves, &1))
      {:error, _no_children} -> [code]
    end
  end

  @regions [
             {"americas", :"019"},
             {"europe", :"150"},
             {"asia", :"142"},
             {"oceania", :"009"},
             {"africa", :"002"}
           ]
           |> Map.new(fn {region, code} ->
             codes = leaves |> then(& &1.(&1, code)) |> Enum.uniq()
             {region, Enum.map(codes -- @not_countries, &to_string/1)}
           end)
           |> Map.put("gulf", ~w(AE BH KW OM QA SA))

  @countries @regions |> Map.values() |> List.flatten() |> Enum.uniq() |> Enum.sort()

  @doc "The ISO 3166 code of every country."
  @spec codes() :: [String.t()]
  def codes, do: @countries

  @doc "The `validator:` of a field that holds one code, taken as people type it. Whether it may be empty the resource says."
  @spec valid(atom(), String.t() | nil) ::
          {:ok, atom(), String.t() | nil} | {:error, atom(), String.t()}
  def valid(field, nil), do: {:ok, field, nil}

  def valid(field, typed) do
    code = typed |> String.trim() |> String.upcase()

    if code in @countries,
      do: {:ok, field, code},
      else: {:error, field, dgettext_noop("errors", "is not a country")}
  end

  @doc "Every country as the choices of a field that takes one, `{name, code}` by name."
  @spec choices() :: [{String.t(), String.t()}]
  def choices, do: @countries |> Enum.map(&{name(&1), &1}) |> Localized.sort_by(&elem(&1, 0))

  @doc "The name of a country in the reader's language, or its code when it has none."
  @spec name(String.t()) :: String.t()
  def name(@rest), do: gettext("The rest of the world")

  def name(code) do
    case Localize.Territory.display_name(code) do
      {:ok, name} -> name
      {:error, _unknown} -> code
    end
  end

  @impl true
  def render(assigns, field) do
    options = Options.read(field, assigns.state)
    picked = codes_of(assigns.value)
    search = Options.asked(assigns.state, search_key(field))
    region = Options.asked(assigns.state, region_key(field))

    countries =
      options
      |> offered()
      |> Enum.map(&%{code: &1, name: name(&1), note: note(&1, options)})
      |> Localized.sort_by(& &1.name)
      |> Enum.sort_by(&(&1.code != options[:home]))

    shown =
      Enum.filter(
        countries,
        &(in_region?(&1.code, region) and found?(&1.code, &1.name, search))
      )

    assigns =
      assign(assigns,
        picked: MapSet.new(picked),
        hidden: picked -- Enum.map(shown, & &1.code),
        shown: shown,
        search: search,
        region: if(region == "", do: "all", else: region),
        rest?: options[:rest] == true,
        rest: @rest,
        regions: regions(),
        search_name: sibling(assigns.name, field, search_key(field)),
        region_name: sibling(assigns.name, field, region_key(field)),
        count: length(picked)
      )

    ~H"""
    <div id={@id} role="group" aria-labelledby={@label_id} data-role="commerce-countries">
      <UIAdapter.hidden_input :if={!@disabled} name={@name <> "[]"} value="" />
      <UIAdapter.hidden_input
        :for={code <- @hidden}
        :if={!@disabled and not (@rest? and code == @rest)}
        name={@name <> "[]"}
        value={code}
      />
      <div class="flex flex-wrap items-center gap-2">
        <div class="min-w-0 flex-[1_1_200px]">
          <UIAdapter.text_input
            id={@id <> "-search"}
            name={@search_name}
            value={@search}
            type="search"
            placeholder={gettext("Search the countries")}
            aria_label={gettext("Search the countries")}
            phx_debounce={200}
          />
        </div>
        <UIAdapter.segmented_control
          id={@id <> "-region"}
          name={@region_name}
          value={@region}
          options={@regions}
          label={gettext("Part of the world")}
        />
      </div>
      <p class="mt-2 mb-0 text-[11.5px] font-semibold text-[#6f6d68]" aria-live="polite">
        {gettext(
          ".input {$count :number}\n.match $count\n0 {{No country is picked.}}\none {{One country is picked.}}\n* {{{$count} countries are picked.}}",
          count: @count
        )}
      </p>
      <div class="mt-2 grid max-h-[320px] grid-cols-1 gap-2 overflow-y-auto p-0.5 min-[480px]:grid-cols-2 sm:grid-cols-3">
        <UIAdapter.tick_card
          :if={@rest?}
          id={@id <> "-rest"}
          name={@name <> "[]"}
          value={@rest}
          label={name(@rest)}
          note={gettext("Every country in no zone")}
          checked={MapSet.member?(@picked, @rest)}
          disabled={@disabled}
        />
        <UIAdapter.tick_card
          :for={country <- @shown}
          id={@id <> "-" <> country.code}
          name={@name <> "[]"}
          value={country.code}
          label={country.name}
          note={country.note}
          checked={MapSet.member?(@picked, country.code)}
          disabled={@disabled}
        />
      </div>
      <UIAdapter.info
        :if={@shown == []}
        class="mt-2"
        content={gettext("No country is called that. Try another word, or look in All.")}
      />
    </div>
    """
  end

  defp search_key(field), do: "#{field.name}_search"
  defp region_key(field), do: "#{field.name}_region"

  # `form[countries]` beside its search, `form[countries_search]`.
  defp sibling(name, field, key), do: String.replace_suffix(name, "[#{field.name}]", "[#{key}]")

  defp offered(options), do: options[:only] || @countries

  defp note(code, options) do
    case options[:home] do
      ^code -> gettext("Home country")
      _another -> (options[:notes] || %{})[code]
    end
  end

  @doc "Whether a country is in a part of the world (`regions/0`). `all` is every one."
  @spec in_region?(String.t(), String.t()) :: boolean()
  def in_region?(code, region) when is_map_key(@regions, region), do: code in @regions[region]
  def in_region?(_code, _all), do: true

  @doc "Whether somebody who types `search` means the country: a part of its name, or its code."
  @spec found?(String.t(), String.t(), String.t()) :: boolean()
  def found?(_code, _name, ""), do: true

  def found?(code, name, search) do
    words = plain(search)
    String.contains?(plain(name), words) or plain(code) == words
  end

  # Without accents or capitals, so "turkiye" finds "Türkiye".
  defp plain(text),
    do:
      text
      |> String.trim()
      |> String.normalize(:nfd)
      |> String.replace(~r/\p{Mn}/u, "")
      |> String.downcase()

  @doc "The parts of the world, `all` first."
  @spec regions() :: [%{value: String.t(), label: String.t()}]
  def regions do
    [
      %{value: "all", label: gettext("All")},
      %{value: "americas", label: gettext("Americas")},
      %{value: "europe", label: gettext("Europe")},
      %{value: "asia", label: gettext("Asia")},
      %{value: "oceania", label: gettext("Oceania")},
      %{value: "gulf", label: gettext("Gulf")},
      %{value: "africa", label: gettext("Africa")}
    ]
  end

  @impl true
  def parse_params(value, %{options: options}) do
    known = offered(options) ++ if(options[:rest], do: [@rest], else: [])
    value |> codes_of() |> Enum.filter(&(&1 in known)) |> Enum.uniq()
  end

  defp codes_of(codes) when is_list(codes), do: Enum.filter(codes, &(is_binary(&1) and &1 != ""))
  defp codes_of(_none), do: []

  @impl true
  def default_ui, do: %{type: :countries}

  @doc "The names of the countries, the first five and how many more."
  @spec shown(term(), map(), map()) :: String.t() | nil
  def shown(value, _field, _state) do
    case value |> codes_of() |> Enum.map(&name/1) |> Localized.sort_by(& &1) |> Enum.split(5) do
      {[], []} -> nil
      {names, []} -> Localized.list(names)
      {names, more} -> Localized.list(names ++ [gettext("{$count} more", count: length(more))])
    end
  end
end
