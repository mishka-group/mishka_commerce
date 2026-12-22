# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.Draft do
  @moduledoc """
  The parts of a product as the editor holds them while a person types: one map with text keys, the param `"draft"` of the
  form. What a person types stays as they typed it until the save reads it (`MishkaCommerceWeb.Parts.Catalogue.Editor.Check`).

  | Key | What |
  |---|---|
  | `"texts"` | the words of each language of the store, by its code |
  | `"options"` | rows of `"key"`, `"id"`, `"name"`, `"values"` |
  | `"variants"` | rows of `"key"`, `"id"`, `"values"` (the value of each option, by the option's key) and the cells of the grid |
  | `"photos"` | rows of `"key"`, `"id"`, `"media_id"`, `"url"`, `"alt"`, `"shows"` (the key of a variant) |
  | `"parts"` | what a set is made of: `"key"` is the variant's id, with a `"quantity"` |
  | `"related"` | the products beside it: `"key"` is the product's id |

  The server owns the rows and the browser only fills their cells: `merge/2` takes a cell it knows of a row that is there,
  and nothing else a page may send. Rows come and go by the functions here, each answering `{:ok, draft}`,
  `{:refuse, sentence}`, or `{:ask, lost, draft}` when variants that are saved would go.

  A variant keeps its price, its stock, its code and itself as options change around it. A value added to an option makes
  new ones that start with the price, the cost and the weight of the first.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Content
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.FieldTypes.{Money, StructFields}

  @words ~w(name tagline description slug seo_title seo_description)
  @cells ~w(sku price before cost stock grams)
  @starts ~w(price before cost grams)
  @money ~w(price before cost)
  @longest 20_000
  @longest_value 60

  @type t :: map()
  @typedoc "A cell two people changed at once: its list, the key of its row, its name, and what the other one saved."
  @type clash :: {String.t(), String.t(), String.t(), term()}
  @type step :: {:ok, t()} | {:refuse, String.t()} | {:ask, [map()], t()}

  @doc "The words a language of the product has."
  @spec words() :: [String.t()]
  def words, do: @words

  @doc "The draft the form in `state` holds, or an empty one while it loads."
  @spec held(map()) :: t()
  def held(%{form: %{source: %{params: %{"draft" => %{"texts" => _texts} = draft}}}}), do: draft
  def held(_still_loading), do: new([])

  ## How it starts

  @doc "The draft of a product that is not made yet, in a store with these `languages`."
  @spec new([String.t()]) :: t()
  def new(languages) do
    %{
      "texts" => Map.new(languages, &{&1, blank_words()}),
      "options" => [],
      "variants" => [blank("n1", %{})],
      "photos" => [],
      "parts" => [],
      "related" => []
    }
  end

  defp blank_words,
    do: Map.new(["state" | @words], &{&1, if(&1 == "state", do: "draft", else: "")})

  defp blank(key, values) do
    @cells
    |> Map.new(&{&1, ""})
    |> Map.merge(%{
      "key" => key,
      "id" => nil,
      "values" => values,
      "active" => "true",
      "kind" => %{}
    })
  end

  @doc "The draft of a saved product, as `MishkaCommerce.Catalogue.ProductSheet` reads it, in the languages of its store."
  @spec from(map()) :: t()
  def from(%{site_id: site_id} = product), do: from(product, Languages.site(site_id))

  @doc "The draft of a saved product in these `languages`."
  @spec from(map(), [String.t()]) :: t()
  def from(product, languages) do
    options = Enum.map(product.options, &option/1)
    currency = product.listed.currency

    %{
      "texts" =>
        Map.new(languages, &{&1, text(Enum.find(product.texts, fn t -> t.language == &1 end))}),
      "options" => options,
      "variants" => Enum.map(product.variants, &variant(&1, options, currency)),
      "photos" => Enum.map(product.photos, &photo/1),
      "parts" => Enum.map(product.parts, &part/1),
      "related" => Enum.map(product.related, &beside(&1.related_product))
    }
  end

  defp text(nil), do: blank_words()

  defp text(text) do
    Map.new(["state" | @words], &{&1, to_string(Map.get(text, String.to_existing_atom(&1)))})
  end

  defp option(%{id: id, name: name, values: values}),
    do: %{"key" => id, "id" => id, "name" => name, "values" => values}

  defp variant(variant, options, currency) do
    values =
      for %{"key" => key, "name" => name} <- options,
          value = variant.option_values[name],
          into: %{},
          do: {key, value}

    Map.merge(blank(variant.id, values), %{
      "id" => variant.id,
      "sku" => to_string(variant.sku),
      "price" => money(variant.price_minor, currency),
      "before" => money(variant.compare_at_minor, currency),
      "cost" => money(variant.cost_minor, currency),
      "grams" => to_string(variant.weight_grams),
      "active" => to_string(variant.active),
      "kind" => variant.kind_data || %{}
    })
  end

  # A cost the person may not see is `nil` here, and its cell is neither drawn nor saved.
  defp money(%Ash.ForbiddenField{}, _currency), do: nil
  defp money(minor, currency), do: Money.text(minor, currency) || ""

  defp photo(photo) do
    %{
      "key" => photo.id,
      "id" => photo.id,
      "media_id" => photo.media_id,
      "url" => photo.picture && photo.picture.relative_path,
      "alt" => to_string(photo.alt),
      "shows" => to_string(photo.variant_id)
    }
  end

  defp part(%{quantity: quantity, part_variant: variant}),
    do: variant |> part_row() |> Map.put("quantity", to_string(quantity))

  @doc "The row of a variant as a part of a set, one unit of it."
  @spec part_row(map()) :: map()
  def part_row(%{id: id, price_minor: price, listed: listed}) do
    name = Bidi.listed([listed.product, listed.label])
    row = %{"key" => id, "quantity" => "1", "name" => name, "photo" => listed.photo}
    Map.merge(row, %{"minor" => price, "to_sell" => listed.to_sell})
  end

  @doc "The row of a product shown beside another."
  @spec beside(map()) :: map()
  def beside(%{id: id, listed: listed} = product),
    do: %{
      "key" => id,
      "name" => listed.name,
      "photo" => listed.photo,
      "status" => to_string(product.status)
    }

  ## What a person types

  @doc "The draft with the cells of `typed`, what the browser posted, put into the rows it has."
  @spec merge(t(), term()) :: t()
  def merge(draft, %{} = typed) do
    draft
    |> Map.update!("texts", &texts(&1, typed["texts"]))
    |> Map.update!("options", &cells(&1, typed["options"], ["name"]))
    |> Map.update!("variants", &grid(&1, typed["variants"]))
    |> Map.update!("photos", &cells(&1, typed["photos"], ["alt", "shows"]))
    |> Map.update!("parts", &cells(&1, typed["parts"], ["quantity"]))
  end

  def merge(draft, _nothing_typed), do: draft

  defp texts(held, %{} = typed) do
    Map.new(held, fn {language, words} -> {language, filled(words, typed[language], @words)} end)
  end

  defp texts(held, _none), do: held

  defp cells(rows, %{} = typed, names), do: Enum.map(rows, &filled(&1, typed[&1["key"]], names))
  defp cells(rows, _none, _names), do: rows

  defp grid(rows, %{} = typed) do
    rows
    |> cells(typed, ["active" | @cells])
    |> Enum.map(fn %{"key" => key} = row ->
      case typed[key] do
        %{"kind" => %{} = kind} -> %{row | "kind" => StructFields.wrapped(kind)}
        _no_kind -> row
      end
    end)
  end

  defp grid(rows, _none), do: rows

  defp filled(row, %{} = typed, names) do
    for name <- names,
        value = typed[name],
        is_binary(value) and Map.get(row, name) != nil,
        reduce: row,
        do: (row -> %{row | name => String.slice(value, 0, @longest)})
  end

  defp filled(row, _none, _names), do: row

  @doc """
  What a person typed before and did not save, over the draft of now: the rows are theirs, and one that is gone since is a new
  one.
  """
  @spec again(t(), term()) :: t()
  def again(draft, %{} = kept) do
    texts =
      Map.new(draft["texts"], fn {code, words} ->
        {code, Map.merge(words, Map.get(kept["texts"] || %{}, code, %{}))}
      end)

    for list <- ["options", "variants", "photos", "parts", "related"],
        rows = kept[list],
        is_list(rows),
        into: %{draft | "texts" => texts} do
      there = Enum.map(draft[list], & &1["id"])
      {list, Enum.map(rows, &if(&1["id"] in there, do: &1, else: Map.replace(&1, "id", nil)))}
    end
  end

  ## Languages

  @doc "Fills the empty words of `language` with those of the `main` one. The address is made from its own name."
  @spec fill(t(), String.t(), String.t()) :: step()
  def fill(%{"texts" => texts} = draft, language, main) do
    case texts do
      %{^language => words, ^main => from} ->
        copied =
          for word <- @words -- ["slug"], blank?(words[word]), into: words, do: {word, from[word]}

        {:ok, put_in(draft, ["texts", language], copied)}

      _no_such_language ->
        {:ok, draft}
    end
  end

  @doc "Sets `language` live or takes it back to a draft, once the product is saved."
  @spec language_state(t(), String.t(), String.t()) :: step()
  def language_state(%{"texts" => texts} = draft, language, state)
      when is_map_key(texts, language) and state in ["live", "draft"],
      do: {:ok, put_in(draft, ["texts", language, "state"], state)}

  def language_state(draft, _language, _state), do: {:ok, draft}

  @doc "Lets the address of `language` be made from its name again."
  @spec follow_name(t(), String.t()) :: step()
  def follow_name(%{"texts" => texts} = draft, language) when is_map_key(texts, language),
    do: {:ok, put_in(draft, ["texts", language, "slug"], "")}

  def follow_name(draft, _language), do: {:ok, draft}

  ## Options and variants

  @doc "Adds an empty option, up to the most a product has."
  @spec add_option(t()) :: step()
  def add_option(%{"options" => options, "parts" => parts} = draft) do
    cond do
      parts != [] ->
        {:refuse, gettext("A set has no options. Take its parts out first.")}

      length(options) >= Content.limits().options ->
        {:refuse,
         gettext("A product has {$most} options at most.", most: Content.limits().options)}

      true ->
        row = %{"key" => next(options, "o"), "id" => nil, "name" => "", "values" => []}
        {:ok, %{draft | "options" => options ++ [row]}}
    end
  end

  @doc "Takes an option away: of the variants that are the same without it, the first stays."
  @spec remove_option(t(), String.t()) :: step()
  def remove_option(%{"options" => options} = draft, key),
    do: refit(draft, Enum.reject(options, &(&1["key"] == key)))

  @doc "Adds the values of `text`, parted by commas, to an option. One that is there already is left out."
  @spec add_values(t(), String.t(), term()) :: step()
  def add_values(%{"options" => options} = draft, key, text) when is_binary(text) do
    with %{"values" => held} = option <- row(options, key),
         [_first | _more] = new <- new_values(text, held) do
      cond do
        Enum.any?(new, &String.contains?(&1, "/")) ->
          {:refuse, gettext("A value can't hold a slash: it parts the values of a variant.")}

        Enum.any?(new, &(String.length(&1) > @longest_value)) ->
          {:refuse, gettext("A value has {$most} characters at most.", most: @longest_value)}

        true ->
          within(draft, put_row(options, %{option | "values" => held ++ new}))
      end
    else
      _nothing_to_add -> {:ok, draft}
    end
  end

  def add_values(draft, _key, _hostile), do: {:ok, draft}

  defp new_values(text, held) do
    text
    |> String.split([",", "\n", "،", "、"])
    |> Enum.map(&(&1 |> String.trim() |> String.replace(~r/\s+/u, " ")))
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq_by(&String.downcase/1)
    |> Enum.reject(fn value ->
      Enum.any?(held, &(String.downcase(&1) == String.downcase(value)))
    end)
  end

  defp within(draft, options) do
    most = Content.limits().variants

    case options |> live() |> Enum.reduce(1, &(length(&1["values"]) * &2)) do
      made when made > most ->
        {:refuse,
         gettext("That makes {$made} variants, and a product has {$most} at most.",
           made: made,
           most: most
         )}

      _within ->
        refit(draft, options)
    end
  end

  @doc "Takes a value off an option, and the variants of it."
  @spec remove_value(t(), String.t(), String.t()) :: step()
  def remove_value(%{"options" => options} = draft, key, value) do
    case row(options, key) do
      %{"values" => values} = option ->
        refit(draft, put_row(options, %{option | "values" => List.delete(values, value)}))

      nil ->
        {:ok, draft}
    end
  end

  # The variants the options make now, each the one that is there or a new one like the first.
  defp refit(%{"options" => before, "variants" => held} = draft, options) do
    counted = if live(options) == live(before), do: held, else: made(live(options), held)
    keys = Enum.map(counted, & &1["key"])
    lost = Enum.filter(held, &(&1["id"] && &1["key"] not in keys))

    photos =
      Enum.map(draft["photos"], fn photo ->
        if photo["shows"] in keys, do: photo, else: %{photo | "shows" => ""}
      end)

    done = %{draft | "options" => options, "variants" => counted, "photos" => photos}
    if lost == [], do: {:ok, done}, else: {:ask, lost, done}
  end

  defp made(options, held) do
    {rows, _left} =
      options
      |> Enum.reduce([%{}], fn %{"key" => key, "values" => values}, made ->
        for one <- made, value <- values, do: Map.put(one, key, value)
      end)
      |> Enum.map_reduce({held, held}, fn values, {left, all} ->
        case Enum.find(left, &same?(&1["values"], values, options)) do
          nil ->
            new = blank(next(all, "n"), values)
            new = Map.merge(new, Map.take(List.first(held) || %{}, @starts))
            {new, {left, [new | all]}}

          row ->
            {%{row | "values" => values}, {List.delete(left, row), all}}
        end
      end)

    rows
  end

  # A variant that has no value of an option yet takes the option's first.
  defp same?(held, values, options) do
    Enum.all?(options, fn %{"key" => key, "values" => [first | _more]} ->
      Map.get(held, key, first) == values[key]
    end)
  end

  @doc "The options that have a value: those that make variants."
  @spec live([map()]) :: [map()]
  def live(options), do: Enum.reject(options, &(&1["values"] == []))

  @doc "What a variant is called: its values in the order of the options, or nothing for the only one."
  @spec label(map(), t()) :: String.t() | nil
  def label(%{"values" => values}, %{"options" => options}) do
    case Bidi.isolated(for %{"key" => key} <- options, do: values[key]) do
      [] -> nil
      values -> Enum.join(values, " / ")
    end
  end

  @doc "Writes the cells that are filled in `typed` into every variant."
  @spec apply_to_all(t(), map()) :: step()
  def apply_to_all(draft, typed) do
    given =
      for name <- ["price", "before", "cost", "grams"],
          value = typed[name],
          is_binary(value) and not blank?(value),
          into: %{},
          do: {name, value}

    {:ok,
     Map.update!(draft, "variants", fn rows ->
       Enum.map(rows, &filled(&1, given, Map.keys(given)))
     end)}
  end

  ## Photos

  @doc "Adds pictures of the library at the end, each once: `%{id:, relative_path:}`."
  @spec add_photo(t(), map()) :: step()
  def add_photo(%{"photos" => photos} = draft, %{id: media_id, relative_path: url} = media) do
    most = Content.limits().photos

    cond do
      Enum.any?(photos, &(&1["media_id"] == media_id)) ->
        {:refuse, gettext("That photo is here already.")}

      length(photos) >= most ->
        {:refuse, gettext("A product has {$most} photos at most.", most: most)}

      true ->
        row = %{
          "key" => next(photos, "p"),
          "id" => nil,
          "media_id" => media_id,
          "url" => url,
          "alt" => to_string(Map.get(media, :alt)),
          "shows" => ""
        }

        {:ok, %{draft | "photos" => photos ++ [row]}}
    end
  end

  ## Parts and the products beside it

  @doc "Adds a variant as a part of the set (`part_row/1`), or a product beside this one (`beside/1`)."
  @spec add(t(), String.t(), map()) :: step()
  def add(draft, list, %{"key" => key} = row) when list in ["parts", "related"] do
    rows = draft[list]
    most = Map.fetch!(Content.limits(), String.to_existing_atom(list))

    cond do
      row(rows, key) -> {:ok, draft}
      length(rows) >= most -> {:refuse, too_many(list, most)}
      list == "parts" and live(draft["options"]) != [] -> {:refuse, no_options()}
      true -> {:ok, %{draft | list => rows ++ [row]}}
    end
  end

  defp too_many("parts", most), do: gettext("A set has {$most} parts at most.", most: most)
  defp too_many("related", most), do: gettext("Up to {$most} products.", most: most)
  defp no_options, do: gettext("A set has no options. Take the options away first.")

  @doc "Takes a row off a list of the draft."
  @spec remove(t(), String.t(), String.t()) :: step()
  def remove(draft, list, key) when list in ["photos", "parts", "related"],
    do: {:ok, Map.update!(draft, list, fn rows -> Enum.reject(rows, &(&1["key"] == key)) end)}

  @doc "Moves a row of a list one place, `earlier` or `later`, or to the `first`."
  @spec move(t(), String.t(), String.t(), String.t()) :: step()
  def move(draft, list, key, way) when list in ["photos", "parts", "related"] do
    rows = draft[list]

    case Enum.find_index(rows, &(&1["key"] == key)) do
      nil -> {:ok, draft}
      at -> {:ok, %{draft | list => Enum.slide(rows, at, place(way, at, length(rows) - 1))}}
    end
  end

  defp place("earlier", at, _last), do: max(at - 1, 0)
  defp place("later", at, last), do: min(at + 1, last)
  defp place("first", _at, _last), do: 0
  defp place(_unknown, at, _last), do: at

  ## Two people at once

  @doc """
  What a person has when somebody else saved in between: `base` is what both began with, `mine` what this one holds and
  `theirs` what is saved now. What only the other changed is taken in, their new rows too. Where both did, mine stays, and
  the cell comes back beside the draft with what they saved. A row they took away goes when it was left alone here.
  """
  @spec meanwhile(t(), t(), t()) :: {t(), [clash()]}
  def meanwhile(base, mine, theirs) do
    {texts, of_texts} =
      together(mine["texts"], fn {language, words} ->
        both({"texts", language}, base["texts"][language], words, theirs["texts"][language])
      end)

    {lists, of_lists} = together(Map.delete(mine, "texts"), &rows(&1, base, theirs))
    draft = lists |> Map.new() |> Map.put("texts", Map.new(texts))
    {draft, of_texts ++ of_lists}
  end

  defp rows({list, mine}, base, theirs) do
    base = base[list]
    theirs = theirs[list]

    cond do
      mine == base -> {{list, theirs}, []}
      theirs == base -> {{list, mine}, []}
      true -> apart(list, base, mine, theirs)
    end
  end

  defp apart(list, base, mine, theirs) do
    base = Map.new(base, &{&1["key"], &1})
    now = Map.new(theirs, &{&1["key"], &1})
    here = Map.new(mine, &{&1["key"], &1})
    left = Enum.filter(mine, &(is_map_key(now, &1["key"]) or base[&1["key"]] != &1))

    {kept, clashes} =
      together(left, fn %{"key" => key} = row ->
        case now[key] do
          nil -> {{key, Map.replace(row, "id", nil)}, []}
          their_row -> both({list, key}, base[key], row, their_row)
        end
      end)

    new = for %{"key" => key} = row <- theirs, !base[key] and !here[key], do: row
    {{list, Enum.map(kept, &elem(&1, 1)) ++ new}, clashes}
  end

  defp both({list, key}, base, mine, theirs) do
    names = mine |> Map.merge(theirs) |> Map.keys()

    {cells, clashes} =
      together(names, fn name ->
        case cell(name, base && base[name], mine[name], theirs[name]) do
          {:both, value} -> {{name, value}, [{list, key, name, theirs[name]}]}
          {:one, value} -> {{name, value}, []}
        end
      end)

    {{key, Map.new(cells)}, clashes}
  end

  defp cell(name, base, mine, theirs) do
    cond do
      mine == base or alike?(name, mine, theirs) -> {:one, theirs}
      theirs == base -> {:one, mine}
      is_map(mine) and is_map(theirs) -> inner(base || %{}, mine, theirs)
      true -> {:both, mine}
    end
  end

  defp inner(base, mine, theirs) do
    names = mine |> Map.merge(theirs) |> Map.keys()
    cells = Map.new(names, &{&1, cell(&1, base[&1], mine[&1], theirs[&1])})
    who = if Enum.any?(cells, &match?({_name, {:both, _value}}, &1)), do: :both, else: :one
    {who, Map.new(cells, fn {name, {_who, value}} -> {name, value} end)}
  end

  defp alike?(name, mine, theirs)
       when name in @money and is_binary(mine) and is_binary(theirs) do
    with {one, ""} <- Decimal.parse(mine), {other, ""} <- Decimal.parse(theirs) do
      Decimal.equal?(one, other)
    else
      _words -> mine == theirs
    end
  end

  defp alike?(_name, mine, theirs), do: mine == theirs

  defp together(items, merge) do
    {merged, clashes} = items |> Enum.map(merge) |> Enum.unzip()
    {merged, Enum.concat(clashes)}
  end

  ## Rows

  @doc "The row `key` of a list, or nothing."
  @spec row([map()], String.t()) :: map() | nil
  def row(rows, key), do: Enum.find(rows, &(&1["key"] == key))

  defp put_row(rows, %{"key" => key} = row),
    do: Enum.map(rows, &if(&1["key"] == key, do: row, else: &1))

  defp next(rows, letter) do
    taken =
      for %{"key" => <<^letter::binary-size(1), number::binary>>} <- rows, do: number(number)

    letter <> to_string(Enum.max(taken, fn -> 0 end) + 1)
  end

  defp number(text) do
    case Integer.parse(text) do
      {number, ""} -> number
      _an_id -> 0
    end
  end

  @doc "Whether a cell holds nothing."
  @spec blank?(term()) :: boolean()
  def blank?(text), do: is_nil(text) or String.trim(text) == ""
end
