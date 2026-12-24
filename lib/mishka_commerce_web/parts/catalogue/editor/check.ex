# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.Check do
  @moduledoc """
  Reads what a person typed in the product editor (`MishkaCommerceWeb.Parts.Catalogue.Editor.Draft`): the `content` a save
  takes (`MishkaCommerce.Catalogue.Content`), what is wrong with it, and what is missing before the product can be sold.

  `about` is what the page knows of the store, the form's `about` default: `:currency`, `:languages` with the main one
  first, `:variant_kind`, the struct of what the kind keeps for a variant, and `:follows_parts?` for a set whose price is
  the sum of its parts.

  A mistake is `{key, sentence}` under the field of the form that draws it, the key naming the cell: `{"n2.price", ...}`
  under `:variants_grid`, `{"en.name", ...}` under `:draft`, `{"en.slug", ...}` under `:listing`.

  An option nobody filled in is not one, and a language with no word in it is one the product is not translated to. A
  new variant with no code gets one, while an emptied box of a saved one keeps the code it has.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.Look
  alias MishkaCommerce.Helpers.TypedNumber
  alias MishkaCommerceWeb.FieldTypes.{Money, StructFields}
  alias MishkaCommerceWeb.FormTemplates.Meanwhile
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.Draft
  alias MishkaGervaz.Errors

  @most_grams 1_000_000
  @most_units 99_999
  @search ~w(.slug .seo_title .seo_description)
  @lengths %{
    "name" => 120,
    "tagline" => 160,
    "description" => 20_000,
    "slug" => 200,
    "seo_title" => 120,
    "seo_description" => 160
  }
  @fields %{
    texts: :draft,
    options: :variants_grid,
    variants: :variants_grid,
    photos: :photos_box,
    parts: :parts_box,
    related: :related_box
  }

  @type about :: map()
  @type mistakes :: %{atom() => [{String.t(), String.t()} | String.t()]}

  @doc "The fields of the form that draw the parts of the product, and so their mistakes."
  @spec boxes() :: [atom()]
  def boxes, do: [:listing | Map.values(@fields)]

  @doc "The longest text a word of a language may be."
  @spec longest(String.t()) :: pos_integer()
  def longest(word), do: Map.fetch!(@lengths, word)

  ## What is wrong

  @doc """
  The mistakes a save would stop at. While the form is filled in for the first time (`:typing`) only what cannot be read
  is one; an empty box is, once a save was refused (`:save`).
  """
  @spec mistakes(Draft.t(), about(), :typing | :save) :: mistakes()
  def mistakes(draft, about, moment) do
    said =
      words(draft, about, moment) ++
        options(draft, moment) ++
        Enum.flat_map(draft["options"], &colors/1) ++
        Enum.flat_map(draft["variants"], &variant(&1, about)) ++
        Enum.flat_map(draft["parts"], &part/1)

    boxed(said)
  end

  defp boxed(said) do
    said
    |> Enum.uniq()
    |> Enum.group_by(&box/1, fn {_list, wrong} -> wrong end)
  end

  defp box({:texts, {key, _sentence}}) do
    if String.ends_with?(key, @search), do: :listing, else: :draft
  end

  defp box({list, _wrong}), do: @fields[list]

  defp words(%{"texts" => texts}, %{languages: [main | _others]} = _about, moment) do
    long =
      for {language, words} <- texts,
          {word, most} <- @lengths,
          String.length(words[word]) > most,
          do:
            {:texts,
             {"#{language}.#{word}",
              gettext(
                ".input {$most :number}\n.match $most\none {{{$most} character at most.}}\n* {{{$most} characters at most.}}",
                most: most
              )}}

    if moment == :save and Draft.blank?(texts[main]["name"]),
      do: [{:texts, {"#{main}.name", nameless(main)}} | long],
      else: long
  end

  defp words(_draft, _no_languages, _moment), do: []

  defp nameless(main) do
    gettext("Give it a name in {$language}: it is what a buyer reads first.",
      language: Languages.name(main)
    )
  end

  defp options(_draft, :typing), do: []

  defp options(%{"options" => options}, :save) do
    named = Enum.map(options, &String.downcase(String.trim(&1["name"])))

    options
    |> Enum.with_index()
    |> Enum.flat_map(fn {%{"key" => key, "values" => values}, at} ->
      name = Enum.at(named, at)

      cond do
        name == "" and values == [] ->
          []

        name == "" ->
          [{:options, {key, gettext("Name this option, such as Size.")}}]

        values == [] ->
          [{:options, {key, gettext("Add a value, or take this option away.")}}]

        name in Enum.take(named, at) ->
          [{:options, {key, gettext("Another option has this name.")}}]

        true ->
          []
      end
    end)
  end

  defp colors(%{"key" => key, "looks" => looks}) do
    for {value, %{"color" => typed}} <- looks,
        not Draft.blank?(typed),
        Look.color(typed) == :error,
        do:
          {:options,
           {key, gettext("The colour of {$value}: six digits, such as #8f9f7c.", value: value)}}
  end

  defp variant(%{"key" => key} = row, about) do
    cells = [
      {"price", amount(row["price"], about, :above_zero)},
      {"before", amount(row["before"], about, :above_zero)},
      {"cost", amount(row["cost"], about, 0)},
      {"grams", whole(row["grams"], @most_grams)},
      {"stock", whole(row["stock"], @most_units)}
    ]

    for({cell, {:error, sentence}} <- cells, do: {:variants, {"#{key}.#{cell}", sentence}}) ++
      kind(row, about)
  end

  defp kind(%{"key" => key} = row, about) do
    case kind_data(row, about) do
      {:error, _problems} ->
        [{:variants, {"#{key}.kind", gettext("A setting needs another look.")}}]

      _read ->
        []
    end
  end

  @doc "What the kind keeps for a variant: `{:ok, data}`, the problems of what was typed, or `:none`."
  @spec kind_data(map(), about()) :: {:ok, map()} | {:error, map()} | :none
  def kind_data(%{"kind" => typed}, %{variant_kind: struct})
      when is_atom(struct) and not is_nil(struct) do
    case StructFields.parse_params(typed, %{options: [struct: struct]}) do
      %{"problems" => _problems} = held -> {:error, held}
      data -> {:ok, data}
    end
  end

  def kind_data(_row, _about), do: :none

  defp part(%{"key" => key, "quantity" => typed}) do
    case whole(typed, 99) do
      {:ok, units} when units in 1..99//1 -> []
      _none -> [{:parts, {key, gettext("From 1 to 99.")}}]
    end
  end

  defp amount(typed, %{currency: currency}, least),
    do: Money.read(typed, kept: :amount, currency: currency, min: least, max: Amount.most())

  defp whole(typed, most) do
    with false <- Draft.blank?(typed),
         {:ok, number} <- TypedNumber.read(typed, decimals: 0),
         units = Decimal.to_integer(number),
         true <- units <= most do
      {:ok, units}
    else
      true -> {:ok, nil}
      false -> {:error, gettext("{$most} or less.", most: MishkaCmsCore.Localized.number(most))}
      {:error, _reason} -> {:error, gettext("A whole number, such as 12.")}
    end
  end

  ## What a save is given

  @doc "The `content` of the save, of a draft with no mistakes."
  @spec content(Draft.t(), about()) :: map()
  def content(draft, about) do
    options = named(draft["options"])
    values = Map.new(draft["variants"], &{&1["key"], values(&1, options)})

    %{
      texts: Enum.map(written(draft, about), &text(&1, draft["texts"], about)),
      options: Enum.map(options, &given(&1, option(&1, about))),
      variants: Enum.map(draft["variants"], &sold(&1, values, about)),
      photos: Enum.map(draft["photos"], &photo(&1, values)),
      parts:
        Enum.map(draft["parts"], &%{part_variant_id: &1["key"], quantity: number(&1["quantity"])}),
      related: Enum.map(draft["related"], &%{related_product_id: &1["key"]})
    }
  end

  defp option(%{"name" => name, "values" => values, "looks" => looks, "words" => words}, about) do
    looks =
      Map.new(looks, fn {value, look} ->
        {value, %{color: typed(look["color"]), media_id: look["media_id"]}}
      end)

    texts =
      for language <- Enum.drop(about.languages, 1), said = words[language] do
        said_values = Map.reject(said["values"], fn {_value, word} -> Draft.blank?(word) end)
        %{language: language, name: typed(said["name"]), values: said_values}
      end

    %{name: name, values: values, looks: looks, texts: texts}
  end

  @doc "The key of each row of the content, in the order the save is given them, so its errors find their cell."
  @spec keys(Draft.t(), about()) :: %{atom() => [String.t()]}
  def keys(draft, about) do
    lists =
      for list <- [:variants, :photos, :parts, :related], do: {list, rows(draft[to_string(list)])}

    lists
    |> Map.new()
    |> Map.merge(%{texts: written(draft, about), options: rows(named(draft["options"]))})
  end

  defp rows(list), do: Enum.map(list, & &1["key"])

  defp named(options),
    do: Enum.reject(options, &(Draft.blank?(&1["name"]) and &1["values"] == []))

  defp written(%{"texts" => texts}, %{languages: [main | _others] = languages}) do
    Enum.filter(languages, fn language ->
      words = Map.get(texts, language, %{})
      language == main or Enum.any?(Draft.words(), &(not Draft.blank?(words[&1])))
    end)
  end

  defp text(language, texts, %{languages: [main | _others]}) do
    words = texts[language]

    given = %{
      language: language,
      name: typed(words["name"]),
      tagline: typed(words["tagline"]),
      description: typed(words["description"]),
      slug: typed(words["slug"]),
      seo_title: typed(words["seo_title"]),
      seo_description: typed(words["seo_description"])
    }

    if language == main, do: given, else: Map.put(given, :state, state(words["state"]))
  end

  defp state("live"), do: :live
  defp state(_draft), do: :draft

  defp typed(text), do: if(Draft.blank?(text), do: nil, else: text)

  defp values(%{"values" => held}, options) do
    for %{"key" => key, "name" => name} <- options,
        value = held[key],
        into: %{},
        do: {String.trim(name), value}
  end

  defp sold(%{"key" => key} = row, values, about) do
    facts = %{
      option_values: values[key],
      price: money(row["price"], about),
      compare_at: money(row["before"], about),
      weight_grams: number(row["grams"]),
      active: row["active"] == "true"
    }

    facts
    |> with_code(row)
    |> with_cost(row, about)
    |> with_kind(kind_data(row, about))
    |> with_custom(row, about)
    |> then(&given(row, &1))
  end

  defp with_code(facts, %{"sku" => sku}),
    do: if(Draft.blank?(sku), do: facts, else: Map.put(facts, :sku, sku))

  defp with_cost(facts, %{"cost" => nil}, _about), do: facts

  defp with_cost(facts, %{"cost" => cost}, about),
    do: Map.put(facts, :cost, money(cost, about))

  defp with_kind(facts, {:ok, data}), do: Map.put(facts, :kind_data, data)
  defp with_kind(facts, _none), do: facts

  defp with_custom(facts, %{"custom" => typed}, %{custom: %{variant: [_one | _more] = asked}}) do
    unanswered =
      for %{field: %{kind: "yes_no", needed: true, key: key}} <- asked,
          into: %{},
          do: {key, false}

    Map.put(facts, :custom, Map.merge(unanswered, typed))
  end

  defp with_custom(facts, _row, _about), do: facts

  defp photo(%{"media_id" => media_id, "alt" => alt, "shows" => shows} = row, values) do
    facts = %{media_id: media_id, alt: typed(alt)}

    shown =
      case values do
        %{^shows => values} -> Map.put(facts, :variant, values)
        _none -> Map.put(facts, :variant_id, nil)
      end

    given(row, shown)
  end

  defp given(%{"id" => id}, facts) when is_binary(id), do: Map.put(facts, :id, id)
  defp given(_new, facts), do: facts

  defp money(typed, %{currency: currency}) do
    {:ok, money} = Money.read(typed, kept: :amount, currency: currency)
    money
  end

  defp number(typed) do
    {:ok, number} = whole(typed, @most_grams)
    number
  end

  @doc "The units on the shelf typed for the variants that are new, by their option values."
  @spec stock(Draft.t()) :: %{map() => pos_integer()}
  def stock(draft) do
    options = named(draft["options"])

    for %{"id" => nil, "stock" => typed} = row <- draft["variants"],
        units = number(typed),
        units > 0,
        into: %{},
        do: {values(row, options), units}
  end

  ## What the save refused

  @doc """
  The refusals of the parts of a product, each under the field that draws it and keyed by its cell. `errors` are those of
  the changeset that `of_parts?/1`.
  """
  @spec refused([map()], Draft.t(), about()) :: mistakes()
  def refused(errors, draft, about) do
    keys = keys(draft, about)

    errors |> Enum.flat_map(&placed(&1, keys, draft)) |> boxed()
  end

  @doc """
  What two people changed at once (`MishkaCommerceWeb.Parts.Catalogue.Editor.Draft.meanwhile/3`), under the field that draws
  it and keyed by its cell: what the other one saved, so a person sees it before a second save writes over it.
  """
  @spec meanwhile([Draft.clash()]) :: mistakes()
  def meanwhile(clashes) do
    clashes
    |> Enum.map(fn {list, key, cell, theirs} ->
      list = String.to_existing_atom(list)
      {list, {name(list, key, cell), Meanwhile.said(shown(cell, theirs))}}
    end)
    |> boxed()
  end

  defp shown("state", "live"), do: gettext("Live")
  defp shown("state", _state), do: gettext("Draft")
  defp shown("active", "true"), do: gettext("On sale")
  defp shown("active", _off), do: gettext("Not on sale")
  defp shown("values", [_ | _] = values), do: Localized.list(values)
  defp shown(cell, theirs) when cell in ["shows", "kind"] or is_map(theirs), do: :another
  defp shown(_cell, theirs) when is_binary(theirs), do: if(!Draft.blank?(theirs), do: theirs)
  defp shown(_cell, theirs) when is_number(theirs), do: to_string(theirs)
  defp shown(_cell, _nothing), do: nil

  defp placed(%{path: [:content, list, index | _deeper]} = error, keys, _draft)
       when is_integer(index) do
    cell = cell(Map.get(error, :field))
    [{list, {name(list, Enum.at(keys[list], index), cell), sentence(error, cell)}}]
  end

  defp placed(%{path: [:content, list | _the_list]} = error, _keys, _draft),
    do: [{list, sentence(error, cell(Map.get(error, :field)))}]

  defp placed(%{field: :price}, _keys, draft) do
    for %{"key" => key, "price" => price, "active" => "true"} <- draft["variants"],
        Draft.blank?(price),
        do: {:variants, {"#{key}.price", gettext("A live product needs a price here.")}}
  end

  defp placed(%{field: :photos}, _keys, _draft),
    do: [{:photos, gettext("A live product needs a photo. Add one, or set it as a draft.")}]

  defp placed(%{field: :variants}, _keys, _draft),
    do: [{:variants, gettext("A live product needs a variant on sale. Or set it as a draft.")}]

  defp placed(error, _keys, _draft), do: [{:variants, sentence(error, "variants")}]

  @doc "Whether an error of the changeset is about a part of the product, not one of its own fields."
  @spec of_parts?(map()) :: boolean()
  def of_parts?(%{path: [:content | _rest]}), do: true
  def of_parts?(%{field: field}), do: field in [:photos, :variants, :price]
  def of_parts?(_error), do: false

  defp name(list, key, _cell) when list in [:options, :photos, :parts, :related],
    do: to_string(key)

  defp name(_texts_or_variants, key, cell), do: "#{key}.#{cell}"

  defp cell(:price), do: "price"
  defp cell(:compare_at), do: "before"
  defp cell(:cost), do: "cost"
  defp cell(:weight_grams), do: "grams"
  defp cell(:kind_data), do: "kind"
  defp cell(:option_values), do: "sku"
  defp cell(field), do: to_string(field)

  defp sentence(%{message: message, vars: vars}, cell) when is_binary(message) do
    said = Errors.translate_error(message, List.wrap(vars) |> Enum.filter(&is_tuple/1))
    Errors.label_message(said, label(cell))
  end

  defp sentence(_another, cell),
    do: gettext("{$what} was not taken. Look it over.", what: label(cell))

  @doc "What a cell is called."
  @spec label(String.t()) :: String.t()
  def label("name"), do: gettext("Name")
  def label("tagline"), do: gettext("Tagline")
  def label("description"), do: gettext("Description")
  def label("slug"), do: gettext("Address")
  def label("seo_title"), do: gettext("Page title")
  def label("seo_description"), do: gettext("Short description")
  def label("state"), do: gettext("Status")
  def label("sku"), do: gettext("SKU")
  def label("price"), do: gettext("Price")
  def label("before"), do: gettext("Price before")
  def label("cost"), do: gettext("Cost")
  def label("stock"), do: gettext("Stock")
  def label("grams"), do: gettext("Weight")
  def label("values"), do: gettext("Values")
  def label("looks"), do: gettext("Colours and pictures")
  def label("options"), do: gettext("Options")
  def label("variants"), do: gettext("Variants")
  def label("photos"), do: gettext("Photos")
  def label("media_id"), do: gettext("This photo")
  def label("alt"), do: gettext("Description of the photo")
  def label("parts"), do: gettext("Parts")
  def label("part_variant_id"), do: gettext("This part")
  def label("quantity"), do: gettext("Units")
  def label("related"), do: gettext("Products beside it")
  def label(_another), do: gettext("This")

  ## What is missing before it can be sold

  @doc """
  What the product still needs before a buyer can see it, as `MishkaCommerce.Catalogue.Sellable` asks it of the saved
  one: `%{what:, words:, to:}`, `to` the start of the ids of the boxes it is about.
  """
  @spec missing(Draft.t(), about(), String.t()) :: [
          %{what: atom(), words: String.t(), to: String.t()}
        ]
  def missing(draft, %{languages: [main | _others]} = about, form_id) do
    sold = Enum.filter(draft["variants"], &(&1["active"] == "true"))
    unpriced = Enum.find(sold, &Draft.blank?(&1["price"]))

    [
      {Draft.blank?(draft["texts"][main]["name"]), :name, gettext("a name"),
       "draft-#{main}-name"},
      {unpriced != nil and not Map.get(about, :follows_parts?, false), :price, priceless(sold),
       "variants_grid-#{unpriced["key"]}-price"},
      {draft["photos"] == [], :photo, gettext("a photo"), "photos_box-add"},
      {sold == [], :variants, gettext("a variant on sale"), "variants_grid"}
    ]
    |> Enum.filter(&elem(&1, 0))
    |> Enum.map(fn {true, what, words, to} ->
      %{what: what, words: words, to: "#{form_id}-form_#{to}"}
    end)
  end

  def missing(_draft, _no_store, _form_id), do: []

  defp priceless([_only]), do: gettext("a price")
  defp priceless(_many), do: gettext("a price on every variant it sells")
end
