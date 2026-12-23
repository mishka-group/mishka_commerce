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
    * `:held` - the zone of each country that cannot be picked here (`%{"DE" => "Europe"}`), which a search for it says
    * `:rest` - `true` to offer "The rest of the world", which is `"*"` in the list

  Names are in the reader's language and sorted by it. A code that is no country is not taken.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Countries, as: Known
  alias MishkaCommerceWeb.FieldTypes.Options
  alias MishkaCommerceWeb.UIAdapter

  @rest "*"

  @doc "The ISO 3166 code of every country (`MishkaCommerce.Countries`, which the domain reads)."
  defdelegate codes, to: Known
  defdelegate valid(field, typed), to: Known
  defdelegate choices, to: Known
  defdelegate name(code), to: Known
  defdelegate in_region?(code, region), to: Known
  defdelegate found?(code, name, search), to: Known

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
        held: held(options[:held], search),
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
      <UIAdapter.info :for={sentence <- @held} class="mt-2" content={sentence} />
      <UIAdapter.info
        :if={@shown == [] and @held == []}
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

  defp offered(options), do: options[:only] || Known.codes()

  @named 3

  defp held(held, search) when is_map(held) and search != "" do
    held
    |> Enum.map(fn {code, zone} -> {name(code), code, zone} end)
    |> Enum.filter(fn {name, code, _zone} -> code != @rest and found?(code, name, search) end)
    |> Localized.sort_by(&elem(&1, 0))
    |> Enum.take(@named)
    |> Enum.map(fn {name, _code, zone} ->
      gettext("{$country} is in {$zone}. Move it on the page of a zone.",
        country: name,
        zone: zone
      )
    end)
  end

  defp held(_none_or_no_search, _search), do: []

  defp note(code, options) do
    case options[:home] do
      ^code -> gettext("Home country")
      _another -> (options[:notes] || %{})[code]
    end
  end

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
