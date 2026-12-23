# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.Held do
  @moduledoc """
  What the form of the product editor holds right now, read off its `state` for the fields, the page and the save alike.

  The page hands the form what it knows of the store in the default `about:`

    * `:site_id`, `:currency`, `:languages` (the main one first) and `:language`, the one that is open;
    * `:kinds`, as `MishkaCommerce.Catalogue.Kinds.choices/1` gives them, `:types`, the store's own words,
      and `:collections`, those kept by hand;
    * `:first_stock?`, whether this person may count the first stock of a new variant here;
    * `:kept`, what they typed before and did not save (`MishkaCommerce.Catalogue.KeptEdit`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Kinds, Look, Looks}
  alias MishkaCommerce.Resources.Calculations.OwnLook
  alias MishkaCommerceWeb.FieldTypes.{Color, StructFields}
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Check, Draft}
  alias MishkaGervaz.Errors
  alias MishkaGervaz.Form.Web.State.Helpers, as: StateHelpers
  alias MishkaGervaz.Helpers

  @nowhere %{
    site_id: nil,
    currency: nil,
    languages: [],
    language: nil,
    kinds: [],
    types: [],
    collections: []
  }
  @sections [:texts, :options, :variants, :photos, :parts, :related]
  @search ~w(slug seo_title seo_description)

  @doc "What the page handed the form of its store, with what the kind that is picked keeps for a variant."
  @spec about(map()) :: map()
  def about(%{defaults: %{about: %{} = about}} = state) do
    Map.merge(about, %{
      variant_kind: Kinds.section(kind(state), :variant, about.site_id),
      follows_parts?: follows_parts?(state)
    })
  end

  def about(_state),
    do: Map.merge(@nowhere, %{variant_kind: nil, follows_parts?: false, first_stock?: false})

  @doc "The value of the field `name` as text."
  @spec text(map(), atom()) :: String.t()
  def text(%{form: %Phoenix.HTML.Form{} = form}, name),
    do: form |> Phoenix.HTML.Form.input_value(name) |> to_string()

  def text(_still_loading, _name), do: ""

  @doc """
  What the record is drawn with while it is filled in: the colour and the icon that are chosen, and those it has while
  nobody chose (`MishkaCommerce.Catalogue.Look`). The record is the product, or one with a tile of its own
  (`MishkaCommerce.Resources.Fragments.OwnTile`), and `site_id` the store it is of.
  """
  @spec chosen(map()) :: map()
  def chosen(%{form: form} = state) do
    own = OwnLook.opts(state.static.resource)
    site_id = if own, do: store(state), else: about(state).site_id
    record = record(state)

    %{
      site_id: site_id,
      color: form |> value(:color) |> Color.read() |> valid(),
      icon: with("" <- text(state, :icon), do: nil),
      untouched: Looks.untouched(record && record.id, Looks.palette(site_id)),
      usual: own[:usual] || Map.get(Kinds.icons(site_id), kind(state), Looks.usual_icon()),
      offered: own[:offered] || Looks.icons()
    }
  end

  defp store(state) do
    case record(state) do
      %{site_id: site_id} -> site_id
      nil -> state.current_user && state.current_user.site_id
    end
  end

  defp valid(typed) do
    case Look.color(typed) do
      {:ok, color} -> color
      :error -> nil
    end
  end

  defp value(%Phoenix.HTML.Form{} = form, name), do: Phoenix.HTML.Form.input_value(form, name)
  defp value(_still_loading, _name), do: nil

  @doc "The kind that is picked."
  @spec kind(map()) :: String.t()
  def kind(state) do
    case text(state, :kind) do
      "" -> Kinds.physical()
      kind -> kind
    end
  end

  @doc "Whether the product is made of others."
  @spec set?(map()) :: boolean()
  def set?(state), do: Draft.held(state)["parts"] != []

  @doc "Whether the price is the sum of the parts."
  @spec follows_parts?(map()) :: boolean()
  def follows_parts?(state), do: set?(state) and text(state, :set_price_way) == "parts"

  @doc "Whether the store counts its units: goods, unless they are not to be counted."
  @spec counted?(map()) :: boolean()
  def counted?(state),
    do: text(state, :count_stock) != "false" and kind(state) == Kinds.physical()

  @doc "Whether the buyers can order it ahead once it is sold out."
  @spec pre_order?(map()) :: boolean()
  def pre_order?(state), do: counted?(state) and text(state, :sold_out_way) == "pre_order"

  @doc "Whether the kind keeps something for the product."
  @spec kind_asks?(map()) :: boolean()
  def kind_asks?(state), do: not is_nil(kind_struct(state))

  @doc "The guarded_struct of what the kind keeps for the product, or nothing."
  @spec kind_struct(map()) :: module() | nil
  def kind_struct(%{defaults: %{about: %{site_id: site_id}}} = state),
    do: Kinds.section(kind(state), :product, site_id)

  def kind_struct(_state), do: nil

  @doc "The saved product the form changes, or nothing for one that is new."
  @spec product(map()) :: map() | nil
  def product(state), do: record(state)

  defp record(%{mode: :update, form: %{data: %{id: _id} = record}}), do: record
  defp record(_new), do: nil

  ## Changes

  @doc "What was changed since the form opened, in a few words: `texts, variants`."
  @spec changed(map()) :: [String.t()]
  def changed(%{start_values: %{values: start}} = state) do
    %{values: now} = StateHelpers.held_values(state)
    {before, draft} = {start[:draft] || %{}, now[:draft] || %{}}

    lists =
      for section <- @sections,
          key = to_string(section),
          part <- parts(section),
          pick(part, before[key]) != pick(part, draft[key]),
          do: said(part)

    fields =
      for {name, value} <- now,
          name != :draft,
          start[name] != value,
          do: said_of_field(name, state)

    Enum.uniq(lists ++ fields)
  end

  def changed(_untouched), do: []

  defp parts(:texts), do: [:texts, :search]
  defp parts(section), do: [section]

  defp pick(:texts, %{} = texts),
    do: Map.new(texts, fn {code, words} -> {code, Map.drop(words, @search)} end)

  defp pick(:search, %{} = texts),
    do: Map.new(texts, fn {code, words} -> {code, Map.take(words, @search)} end)

  defp pick(_whole, held), do: held

  defp said(:texts), do: gettext("texts")
  defp said(:search), do: gettext("search listing")
  defp said(:options), do: gettext("options")
  defp said(:variants), do: gettext("variants")
  defp said(:photos), do: gettext("photos")
  defp said(:parts), do: gettext("parts of the set")
  defp said(:related), do: gettext("products beside it")

  defp said_of_field(name, state) do
    case Enum.find(state.static.fields, &(&1.name == name)) do
      nil -> to_string(name)
      field -> field |> Helpers.get_ui_label() |> String.downcase()
    end
  end

  @retype "retype"

  @doc """
  The fields of the form as they are, to keep for later. No secret is among them, of the product or of a variant, typed or
  read: `retype?/1` says of what was kept that there was one.
  """
  @spec fields(map()) :: map()
  def fields(%{form: %{source: source}, static: %{fields: fields}} = state) do
    names = Enum.map(fields, &to_string(&1.name))
    params = source |> AshPhoenix.Form.params() |> Map.take(names)
    {data, of_product?} = StructFields.without_secrets(params["kind_data"], kind_struct(state))
    {rows, of_variants} = params |> variants() |> Enum.map(&row(&1, about(state))) |> Enum.unzip()

    params
    |> Map.put("kind_data", data)
    |> with_variants(rows)
    |> plain()
    |> then(&if(of_product? or true in of_variants, do: retype(&1), else: &1))
  end

  @doc "Whether a secret was typed when `fields/1` were kept, so it must be typed again."
  @spec retype?(map() | nil) :: boolean()
  def retype?(kept), do: match?(%{@retype => true}, kept)

  @doc "What is kept, with the mark that a secret must be typed again."
  @spec retype(map()) :: map()
  def retype(kept), do: Map.put(kept, @retype, true)

  @older "older"

  @doc """
  `fields` to keep over what was `kept` before and nobody answered yet (its `version` of the product with it). Both are
  kept, and `older/1` reads the one below again.
  """
  @spec over(map(), map() | nil, integer() | nil) :: map()
  def over(fields, nil, _version), do: fields

  def over(fields, %{} = kept, version),
    do: Map.put(fields, @older, %{"params" => kept, "version" => version})

  @doc "What was kept before `kept` and is not answered yet: `{fields, version}`."
  @spec older(map() | nil) :: {map() | nil, integer() | nil}
  def older(%{@older => %{"params" => %{} = params} = older}), do: {params, older["version"]}
  def older(_nothing_below), do: {nil, nil}

  @doc "The fields of the form in `kept`, without the marks beside them."
  @spec of_form(map()) :: map()
  def of_form(kept), do: Map.drop(kept, [@retype, @older])

  defp variants(%{"draft" => %{"variants" => rows}}) when is_list(rows), do: rows
  defp variants(_no_draft), do: []

  defp row(%{"kind" => kind} = row, about) do
    {data, secret?} = StructFields.without_secrets(kind, about[:variant_kind])
    {%{row | "kind" => data}, secret?}
  end

  defp row(row, _about), do: {row, false}

  defp with_variants(%{"draft" => %{} = draft} = params, rows),
    do: %{params | "draft" => Map.put(draft, "variants", rows)}

  defp with_variants(params, _rows), do: params

  defp plain(%_struct{}), do: nil
  defp plain(%{} = map), do: Map.new(map, fn {key, value} -> {to_string(key), plain(value)} end)
  defp plain(list) when is_list(list), do: Enum.map(list, &plain/1)
  defp plain(value) when is_boolean(value) or is_nil(value), do: value
  defp plain(value) when is_atom(value), do: to_string(value)
  defp plain(value), do: value

  ## What needs a look

  @doc """
  What stopped the save, each with the box it is about: `%{words:, to:, language:}`, `to` its id on the page and `language`
  the one it is under.
  """
  @spec problems(map()) :: [
          %{words: String.t(), to: String.t() | nil, language: String.t() | nil}
        ]
  def problems(%{failed_saves: 0}), do: []

  def problems(%{errors: errors, form_errors: form_errors, static: static} = state) do
    of_fields =
      for %{name: name} = field <- static.fields, wrong <- List.wrap(errors[name]) do
        problem(field, wrong, state)
      end

    of_fields ++ Enum.map(form_errors, &%{words: &1, to: nil, language: nil})
  end

  def problems(_still_loading), do: []

  defp problem(%{name: name}, {key, words}, state) when name != :kind_data do
    {language, cell} = place(name, to_string(key))
    to = "#{form_id(state)}_#{name}-#{String.replace(to_string(key), ".", "-")}"

    %{
      words:
        [where(name, language, cell, state), words] |> Enum.reject(&is_nil/1) |> Enum.join(": "),
      to: to,
      language: language
    }
  end

  defp problem(field, {_key, words}, state), do: problem(field, words, state)

  defp problem(%{name: name} = field, words, state) do
    said = Errors.label_message(words, Helpers.get_ui_label(field))
    %{words: said, to: "#{form_id(state)}_#{name}", language: nil}
  end

  defp form_id(%{static: %{id: id}}), do: id <> "-form"

  defp place(field, key) when field in [:draft, :listing] do
    [cell, language | _more] = key |> String.split(".") |> Enum.reverse()
    {language, cell}
  end

  defp place(_field, key), do: {nil, key}

  defp where(field, language, _cell, state) when field in [:draft, :listing] do
    if language != hd(about(state).languages), do: Languages.name(language)
  end

  defp where(:variants_grid, _language, key, state) do
    draft = Draft.held(state)
    row = key |> String.split(".") |> hd()

    cond do
      variant = Draft.row(draft["variants"], row) -> Draft.label(variant, draft)
      option = Draft.row(draft["options"], row) -> if(option["name"] != "", do: option["name"])
      true -> nil
    end
  end

  defp where(:parts_box, _language, key, state) do
    case Draft.row(Draft.held(state)["parts"], key) do
      %{"name" => name} -> name
      nil -> nil
    end
  end

  defp where(_another, _language, _key, _state), do: nil

  @doc "What is missing before the product can be sold (`MishkaCommerceWeb.Parts.Catalogue.Editor.Check.missing/3`)."
  @spec missing(map()) :: [map()]
  def missing(%{form: %{}, static: %{id: id}} = state),
    do: state |> Draft.held() |> Check.missing(about(state), id)

  def missing(_still_loading), do: []
end
