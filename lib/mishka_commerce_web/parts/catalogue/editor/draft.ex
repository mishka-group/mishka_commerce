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
  | `"options"` | rows of `"key"`, `"id"`, `"name"`, `"values"`, and `"looks"`: by its value, a `"color"` as it was typed, a `"media_id"` and its `"url"`; and `"words"`: by the code of each other language, its `"name"` there and the word of each of its `"values"` |
  | `"variants"` | rows of `"key"`, `"id"`, `"values"` (the value of each option, by the option's key) and the cells of the grid |
  | `"photos"` | rows of `"key"`, `"id"`, `"media_id"`, `"url"`, `"alt"`, `"shows"` (the key of a variant) |
  | `"parts"` | what a set is made of: `"key"` is the variant's id, with a `"quantity"` |
  | `"related"` | the products beside it: `"key"` is the product's id |

  The server owns the rows and the browser only fills their cells: `merge/2` takes a cell it knows of a row that is there,
  and nothing else a page may send. Rows come and go by the functions here, each answering `{:ok, draft}`,
  `{:refuse, sentence}`, or `{:ask, lost, draft}` when variants that are saved would go.

  A variant keeps its price, its stock, its code and itself as options change around it. A value added to an option makes
  new ones that start with the price, the cost and the weight of the first.

  A variant that has no value of an option yet takes the option's first. A cost the person may not see is `nil`, and
  its cell is neither drawn nor saved.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.{Content, Look}
  alias MishkaCommerce.Catalogue.Content.Options
  alias MishkaCommerce.Catalogue.Helpers.{CollectionWords, OptionWords}
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.FieldTypes.{Color, Money, StructFields}

  @words ~w(name tagline description slug seo_title seo_description)
  @cells ~w(sku price before cost stock grams)
  @starts ~w(price before cost grams)
  @money ~w(price before cost)
  @no_look %{"color" => "", "media_id" => nil, "url" => nil}
  @longest 20_000
  @longest_value 40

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
      "kind" => %{},
      "custom" => %{}
    })
  end

  @doc "The draft of a saved product, as `MishkaCommerce.Catalogue.ProductSheet` reads it, in the languages of its store."
  @spec from(map()) :: t()
  def from(%{site_id: site_id} = product), do: from(product, Languages.site(site_id))

  @doc "The draft of a saved product in these `languages`."
  @spec from(map(), [String.t()]) :: t()
  def from(product, languages) do
    options = Enum.map(product.options, &option(&1, Enum.drop(languages, 1)))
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

  defp option(
         %{id: id, name: name, values: values, looks: looks, swatches: swatches} = held,
         others
       ) do
    words = Map.new(others, &{&1, option_words(CollectionWords.text(held, &1))})

    looks =
      Map.new(looks || %{}, fn {value, look} ->
        {value,
         %{
           "color" => look["color"] || "",
           "media_id" => look["media_id"],
           "url" => swatches[value][:photo]
         }}
      end)

    row = %{"key" => id, "id" => id, "name" => name, "values" => values}
    fitted(Map.merge(row, %{"looks" => looks, "words" => words}))
  end

  defp option_words(text),
    do: %{"name" => CollectionWords.word(text, :name) || "", "values" => OptionWords.values(text)}

  defp fitted(%{"values" => values} = option) do
    looks = option["looks"] || %{}

    words =
      Map.new(option["words"] || %{}, fn {language, %{"values" => words} = said} ->
        {language, %{said | "values" => Map.new(values, &{&1, words[&1] || ""})}}
      end)

    Map.merge(option, %{
      "looks" => Map.new(values, &{&1, looks[&1] || @no_look}),
      "words" => words
    })
  end

  defp variant(variant, options, currency) do
    values =
      for %{"key" => key, "name" => name} <- options,
          value = variant.option_values[name],
          into: %{},
          do: {key, value}

    Map.merge(blank(variant.id, values), %{
      "id" => variant.id,
      "sku" => to_string(variant.sku),
      "price" => money(variant.price, currency),
      "before" => money(variant.compare_at, currency),
      "cost" => money(variant.cost, currency),
      "grams" => to_string(variant.weight_grams),
      "active" => to_string(variant.active),
      "kind" => variant.kind_data || %{},
      "custom" => variant.custom || %{}
    })
  end

  defp money(%Ash.ForbiddenField{}, _currency), do: nil
  defp money(amount, currency), do: Money.text(amount, currency) || ""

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
  def part_row(%{id: id, price: price, listed: listed}) do
    name = Bidi.listed([listed.product, listed.label])
    row = %{"key" => id, "quantity" => "1", "name" => name, "look" => Look.keep(listed.look)}
    Map.merge(row, %{"price" => price && Amount.kept(price), "to_sell" => listed.to_sell})
  end

  @doc "The row of a product shown beside another."
  @spec beside(map()) :: map()
  def beside(%{id: id, listed: listed} = product),
    do: %{
      "key" => id,
      "name" => listed.name,
      "look" => Look.keep(listed.look),
      "status" => to_string(product.status)
    }

  ## What a person types

  @doc "The draft with the cells of `typed`, what the browser posted, put into the rows it has."
  @spec merge(t(), term()) :: t()
  def merge(draft, %{} = typed) do
    draft
    |> Map.update!("texts", &texts(&1, typed["texts"]))
    |> Map.update!("options", &options(&1, typed["options"]))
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

  defp options(rows, %{} = typed) do
    for %{"key" => key} = row <- cells(rows, typed, ["name"]) do
      row |> recolored(typed[key]) |> reworded(typed[key])
    end
  end

  defp options(rows, _none), do: rows

  defp recolored(%{"looks" => looks} = row, %{"looks" => %{} = colors}),
    do: %{row | "looks" => colored(looks, colors)}

  defp recolored(row, _no_looks), do: row

  defp reworded(%{"words" => held} = row, %{"words" => %{} = typed}) do
    words =
      Map.new(held, fn {language, said} -> {language, said_in(said, typed[language])} end)

    %{row | "words" => words}
  end

  defp reworded(row, _no_words), do: row

  defp said_in(%{"values" => values} = said, %{} = typed) do
    given = if is_map(typed["values"]), do: typed["values"], else: %{}

    words =
      Map.new(values, fn {value, word} ->
        case given[posted_as(value)] do
          new when is_binary(new) -> {value, String.slice(new, 0, @longest)}
          _untouched -> {value, word}
        end
      end)

    filled(%{said | "values" => words}, typed, ["name"])
  end

  defp said_in(said, _nothing_typed), do: said

  defp colored(looks, colors) do
    Map.new(looks, fn {value, look} ->
      case colors[posted_as(value)] do
        %{} = chosen -> {value, %{look | "color" => Color.read(chosen)}}
        _untouched -> {value, look}
      end
    end)
  end

  @doc "The name a value posts its look under: a value is in any language and may hold a bracket."
  @spec posted_as(String.t()) :: String.t()
  def posted_as(value), do: Base.url_encode64(value, padding: false)

  defp grid(rows, %{} = typed) do
    rows
    |> cells(typed, ["active" | @cells])
    |> Enum.map(fn %{"key" => key} = row ->
      row |> kind(typed[key]) |> custom(typed[key])
    end)
  end

  defp grid(rows, _none), do: rows

  defp kind(row, %{"kind" => %{} = kind}), do: %{row | "kind" => StructFields.wrapped(kind)}
  defp kind(row, _no_kind), do: row

  defp custom(%{"custom" => held} = row, %{"custom" => %{} = typed}) do
    answers =
      Map.reject(typed, fn {key, value} ->
        untouched?(key) or (value == "false" and is_nil(held[key]))
      end)

    %{row | "custom" => Map.merge(held, answers)}
  end

  defp custom(row, _none), do: row

  # LiveView's own mark of a box nobody has been in yet, sent beside the boxes.
  defp untouched?(key), do: String.starts_with?(key, "_unused_")

  @doc "Puts a file of the library in a custom field of a variant, by its address."
  @spec variant_file(t(), String.t(), String.t(), String.t()) :: step()
  def variant_file(%{"variants" => rows} = draft, variant, field, url) do
    rows =
      Enum.map(rows, fn
        %{"key" => ^variant, "custom" => held} = row ->
          %{row | "custom" => Map.put(held, field, url)}

        another ->
          another
      end)

    {:ok, %{draft | "variants" => rows}}
  end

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
      {list, Enum.map(rows, &back(list, &1, there))}
    end
  end

  defp back("options", row, there), do: row |> fitted() |> back(there)
  defp back(_list, row, there), do: back(row, there)
  defp back(%{"id" => id} = row, there), do: if(id in there, do: row, else: %{row | "id" => nil})
  defp back(row, _there), do: row

  ## Languages

  @doc "Fills the empty words of `language` with those of the `main` one. The address is made from its own name."
  @spec fill(t(), String.t(), String.t()) :: step()
  def fill(%{"texts" => texts} = draft, language, main) do
    case texts do
      %{^language => words, ^main => from} ->
        copied =
          for word <- @words -- ["slug"], blank?(words[word]), into: words, do: {word, from[word]}

        filled = put_in(draft, ["texts", language], copied)

        {:ok,
         Map.update!(filled, "options", fn rows -> Enum.map(rows, &fill_option(&1, language)) end)}

      _no_such_language ->
        {:ok, draft}
    end
  end

  defp fill_option(%{"name" => name, "words" => words} = option, language) do
    case words do
      %{^language => %{"values" => values} = said} ->
        filled =
          Map.new(values, fn {value, word} -> {value, if(blank?(word), do: value, else: word)} end)

        name = if blank?(said["name"]), do: name, else: said["name"]
        put_in(option, ["words", language], %{"name" => name, "values" => filled})

      _no_such_language ->
        option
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
         gettext(
           ".input {$most :number}\n.match $most\none {{A product has {$most} option at most.}}\n* {{A product has {$most} options at most.}}",
           most: Content.limits().options
         )}

      true ->
        row = %{
          "key" => next(options, "o"),
          "id" => nil,
          "name" => "",
          "values" => [],
          "looks" => %{},
          "words" => Map.new(Map.keys(draft["texts"]), &{&1, option_words(%{})})
        }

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
      case Enum.find_value(new, &unfit/1) do
        nil -> within(draft, put_row(options, fitted(%{option | "values" => held ++ new})))
        problem -> {:refuse, problem}
      end
    else
      _nothing_to_add -> {:ok, draft}
    end
  end

  def add_values(draft, _key, _hostile), do: {:ok, draft}

  defp unfit(value) do
    cond do
      String.contains?(value, "/") ->
        gettext("A value can't hold a slash: it parts the values of a variant.")

      String.length(value) > @longest_value ->
        gettext(
          ".input {$most :number}\n.match $most\none {{A value has {$most} character at most.}}\n* {{A value has {$most} characters at most.}}",
          most: @longest_value
        )

      true ->
        nil
    end
  end

  defp new_values(text, held) do
    text
    |> String.split([",", "\n", "،", "、"])
    |> Enum.map(&Options.tidy/1)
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
         gettext(
           ".input {$made :number}\n.match $made\none {{That makes {$made} variant, and a product has {$most} at most.}}\n* {{That makes {$made} variants, and a product has {$most} at most.}}",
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
        refit(draft, put_row(options, fitted(%{option | "values" => List.delete(values, value)})))

      nil ->
        {:ok, draft}
    end
  end

  @doc "Calls a value of an option by another name. Its variants, their stock and what the value looks like stay."
  @spec rename_value(t(), String.t(), String.t(), term()) :: step()
  def rename_value(%{"options" => options} = draft, key, value, typed) when is_binary(typed) do
    name = Options.tidy(typed)

    with %{"values" => values} = option <- row(options, key),
         true <- value in values and name not in ["", value] do
      cond do
        problem = unfit(name) ->
          {:refuse, problem}

        Enum.any?(values -- [value], &(String.downcase(&1) == String.downcase(name))) ->
          {:refuse, gettext("{$value} is there already.", value: name)}

        true ->
          {:ok, renamed(draft, option, value, name)}
      end
    else
      _nothing_to_rename -> {:ok, draft}
    end
  end

  def rename_value(draft, _key, _value, _hostile), do: {:ok, draft}

  defp renamed(draft, %{"key" => key, "values" => values} = option, value, name) do
    named =
      fitted(%{
        option
        | "values" => Enum.map(values, &if(&1 == value, do: name, else: &1)),
          "looks" => moved(option["looks"], value, name),
          "words" =>
            Map.new(option["words"], fn {language, %{"values" => words} = said} ->
              {language, %{said | "values" => moved(words, value, name)}}
            end)
      })

    variants =
      Enum.map(draft["variants"], fn %{"values" => held} = variant ->
        if held[key] == value, do: %{variant | "values" => %{held | key => name}}, else: variant
      end)

    %{draft | "options" => put_row(draft["options"], named), "variants" => variants}
  end

  defp moved(by_value, value, name) do
    case Map.pop(by_value, value) do
      {nil, others} -> others
      {held, others} -> Map.put(others, name, held)
    end
  end

  @doc "Gives a value of an option a picture of the library, `%{id:, relative_path:}`, or takes it away with `nil`."
  @spec value_picture(t(), String.t(), String.t(), map() | nil) :: step()
  def value_picture(%{"options" => options} = draft, key, value, media) do
    case row(options, key) do
      %{"looks" => %{^value => look} = looks} = option ->
        shown = %{look | "media_id" => media && media.id, "url" => media && media.relative_path}

        {:ok,
         %{
           draft
           | "options" => put_row(options, %{option | "looks" => %{looks | value => shown}})
         }}

      _no_such_value ->
        {:ok, draft}
    end
  end

  @doc "What the variants of the draft are drawn with now, before a save (`MishkaCommerce.Catalogue.Look.of/3`)."
  @spec facts(t(), map()) :: Look.facts()
  def facts(%{"photos" => photos, "options" => options}, chosen) do
    shown = for %{"url" => url, "shows" => key} when is_binary(url) <- photos, do: {key, url}

    Map.merge(chosen, %{
      main: List.first(for {_key, url} <- shown, do: url),
      shared: List.first(for {"", url} <- shown, do: url),
      photos: shown |> Enum.reverse() |> Map.new() |> Map.delete(""),
      options:
        for %{"key" => key, "looks" => looks} <- options do
          {key, Map.new(looks, fn {value, look} -> {value, seen(look)} end)}
        end
    })
  end

  defp seen(%{"color" => typed, "url" => url}) do
    case Look.color(typed) do
      {:ok, color} -> %{color: color, photo: url}
      :error -> %{color: nil, photo: url}
    end
  end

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
        {:refuse,
         gettext(
           ".input {$most :number}\n.match $most\none {{A product has {$most} photo at most.}}\n* {{A product has {$most} photos at most.}}",
           most: most
         )}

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

  defp too_many("parts", most),
    do:
      gettext(
        ".input {$most :number}\n.match $most\none {{A set has {$most} part at most.}}\n* {{A set has {$most} parts at most.}}",
        most: most
      )

  defp too_many("related", most),
    do:
      gettext(
        ".input {$most :number}\n.match $most\none {{Up to {$most} product.}}\n* {{Up to {$most} products.}}",
        most: most
      )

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

  @doc "How many options of the draft lack a word in `language` for their name or for a value that needs one."
  @spec unworded(t(), String.t()) :: non_neg_integer()
  def unworded(%{"options" => options}, language),
    do: Enum.count(options, &unworded?(&1, &1["words"][language]))

  defp unworded?(%{"values" => []}, _said), do: false
  defp unworded?(_option, nil), do: false

  defp unworded?(_option, %{"name" => name, "values" => words}) do
    blank?(name) or
      Enum.any?(words, fn {value, word} -> OptionWords.needs_word?(value) and blank?(word) end)
  end

  @doc "Whether a cell holds nothing."
  @spec blank?(term()) :: boolean()
  def blank?(text), do: is_nil(text) or String.trim(text) == ""
end
