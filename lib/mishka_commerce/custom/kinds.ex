# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Kinds do
  @moduledoc """
  What a kind of custom field decides: how a form asks for it, what a value may be, and how a person reads it. The nine a
  store always has are here, and a plugin adds its own (`MishkaCommerce.Plugin.FieldKind`). No caller asks a plugin itself.

  | Kind | What the record keeps |
  |---|---|
  | `text` | the words, or in a translated field a map of them by language |
  | `number` | `"12.5"`, from 0 to 9,999,999 with two decimals at most |
  | `yes_no` | `true` or `false` |
  | `date` | `"2026-12-02"` |
  | `choice` | the choice as the store wrote it first |
  | `link` | an address that starts with `https://` |
  | `file` | the id of a file in the site's media library, given by its id or its address |
  | `amount` | `%{"amount" => "40.00", "currency" => "USD"}` (`MishkaCommerce.Amount.kept/1`) |
  | `record` | the id of a record of the field's type (`MishkaCommerce.Custom.TypeRecord`), given by its id or its name |

  A field is given as `MishkaCommerce.Custom.Field`, or as one of the fields of a record type: anything with a `kind` and a
  `name`. Every value goes through `cast/3` on the server, whoever sends it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.{Languages, Media}
  alias MishkaCommerce.{Amount, Failure, Plugins}
  alias MishkaCommerce.Catalogue.Helpers.Stores
  alias MishkaCommerce.Conditions.Condition
  alias MishkaCommerce.Custom.{Field, TypeRecord}
  alias MishkaCommerce.Plugin.FieldKind
  alias MishkaCommerce.Resources.Types.Language

  @own ~w(text number yes_no date choice link file amount record)
  @translated ~w(text choice)
  @in_a_type ~w(text number yes_no date link file)
  @most_letters 500
  @most_link 200
  @number %{decimals: 2, min: 0, max: 9_999_999}

  @typedoc "A kind as a page shows it."
  @type t :: %{
          key: String.t(),
          label: String.t(),
          summary: String.t(),
          icon: String.t(),
          plugin: String.t() | nil
        }

  @doc "The kinds a field of the store may be of, the store's own first, in the reader's language."
  @spec all(String.t()) :: [t()]
  def all(site_id) do
    own =
      for {key, label, summary, icon} <- own(),
          do: %{key: key, label: label, summary: summary, icon: icon, plugin: nil}

    own ++ Enum.map(Plugins.infos(FieldKind, site_id), &of_plugin/1)
  end

  defp of_plugin(info) do
    %{
      key: info.key,
      label: info.label,
      summary: info.summary,
      icon: info.icon,
      plugin: info.plugin || info.key
    }
  end

  defp own do
    [
      {"text", gettext("Text"), gettext("Words, on one line or a few"), "doc"},
      {"number", gettext("Number"), gettext("Whole or with decimals"), "hash"},
      {"yes_no", gettext("Yes or no"), gettext("A switch"), "check"},
      {"date", gettext("Date"), gettext("A day from a calendar"), "cal"},
      {"choice", gettext("Choice"), gettext("One of a list you write"), "list"},
      {"link", gettext("Link"), gettext("A web address"), "link"},
      {"file", gettext("File"), gettext("A PDF or a picture from the media library"), "file"},
      {"amount", gettext("Amount"), gettext("Money, in the currency of the store"), "coin"},
      {"record", gettext("Record"), gettext("A record several share, such as a size chart"),
       "layers"}
    ]
  end

  @doc "The kinds a field of a record type may be of, in the reader's language."
  @spec in_a_type(String.t()) :: [t()]
  def in_a_type(site_id), do: site_id |> all() |> Enum.filter(&(&1.key in @in_a_type))

  @doc "Whether the store has the kind now: one of its own, or of a plugin that is on."
  @spec known?(String.t(), String.t()) :: boolean()
  def known?(kind, _site_id) when kind in @own, do: true
  def known?(kind, site_id), do: match?({:ok, _plugin}, Plugins.fetch(FieldKind, kind, site_id))

  @doc "Whether a field of the kind can have a value in each language."
  @spec translated?(String.t()) :: boolean()
  def translated?(kind), do: kind in @translated

  @doc "How the database puts the values of the kind in order (`MishkaCommerce.Custom.FieldValue`)."
  @spec sorts_as(String.t(), String.t()) :: :text | :number
  def sorts_as(kind, _site_id) when kind in ["number", "amount"], do: :number
  def sorts_as(kind, _site_id) when kind in @own, do: :text

  def sorts_as(kind, site_id) do
    case Plugins.fetch(FieldKind, kind, site_id) do
      {:ok, plugin} -> plugin.__contract_values__().sorts_as
      _off -> :text
    end
  end

  @doc """
  How a form asks for a value of the field: `as`, and what goes with it. `as` is `:text`, `:words` (a box for each language),
  `:number`, `:switch`, `:date`, `:choice`, `:file` or `:amount`.
  """
  @spec input(map(), String.t(), String.t()) :: map()
  def input(%{kind: "text", translated: true}, site_id, _language),
    do: %{as: :words, max: @most_letters, languages: Languages.site(site_id)}

  def input(%{kind: "text"}, _site_id, _language), do: %{as: :text, max: @most_letters}
  def input(%{kind: "number"}, _site_id, _language), do: Map.put(@number, :as, :number)
  def input(%{kind: "yes_no"}, _site_id, _language), do: %{as: :switch}
  def input(%{kind: "date"}, _site_id, _language), do: %{as: :date}

  def input(%{kind: "choice"} = field, _site_id, language),
    do: %{as: :choice, choices: Enum.map(field.choices, &{Field.choice(field, &1, language), &1})}

  def input(%{kind: "link"}, _site_id, _language),
    do: %{as: :text, max: @most_link, placeholder: "https://"}

  def input(%{kind: "file"}, _site_id, _language), do: %{as: :file}

  def input(%{kind: "amount"}, site_id, _language),
    do: %{as: :amount, currency: currency(site_id)}

  def input(%{kind: "record", type_id: type_id}, site_id, _language),
    do: %{as: :choice, choices: records(type_id, site_id)}

  def input(%{kind: kind} = field, site_id, _language) do
    with {:ok, plugin} <- Plugins.fetch(FieldKind, kind, site_id),
         {:ok, %{as: as} = input} when as in [:text, :number, :switch, :date, :choice] <-
           Failure.guarded(plugin, :input, [field, site_id]) do
      input
    else
      _off_or_failed -> %{as: :text, max: @most_letters}
    end
  end

  defp records(type_id, site_id) do
    TypeRecord
    |> Ash.Query.filter(type_id == ^type_id and is_nil(archived_at))
    |> Ash.Query.sort(position: :asc)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(&{&1.name, &1.id})
  end

  defp currency(site_id), do: Stores.currencies([site_id])[site_id]

  @doc """
  The value as the record keeps it, `{:ok, nil}` for none, or what is wrong with it, to end a sentence that starts with the
  name of the field.
  """
  @spec cast(term(), map(), String.t()) :: {:ok, term()} | {:error, String.t()}
  def cast(value, field, site_id)
  def cast(nil, _field, _site_id), do: {:ok, nil}

  def cast(value, field, site_id) when is_binary(value) do
    case String.trim(value) do
      "" -> {:ok, nil}
      words -> kept(field, words, site_id)
    end
  end

  def cast(value, field, site_id), do: kept(field, value, site_id)

  defp kept(%{kind: "text", translated: true}, %{} = words, site_id),
    do: translated(words, site_id)

  defp kept(%{kind: "text", translated: true}, "" <> words, site_id),
    do: translated(%{Languages.primary(site_id) => words}, site_id)

  defp kept(%{kind: "text"}, "" <> words, _site_id), do: short(words, @most_letters)

  defp kept(%{kind: "number"}, value, _site_id) do
    case value |> plain_number() |> then(&Condition.number(@number, &1)) do
      %Decimal{} = number -> if fits?(number), do: {:ok, plainly(number)}, else: no_number()
      nil -> no_number()
    end
  end

  defp kept(%{kind: "yes_no"}, value, _site_id) when value in [true, "true", "on", "yes"],
    do: {:ok, true}

  defp kept(%{kind: "yes_no"}, value, _site_id) when value in [false, "false", "off", "no"],
    do: {:ok, false}

  defp kept(%{kind: "yes_no"}, _value, _site_id),
    do: {:error, dgettext("errors", "is yes or no")}

  defp kept(%{kind: "date"}, %Date{} = day, _site_id), do: {:ok, Date.to_iso8601(day)}

  defp kept(%{kind: "date"}, "" <> day, _site_id) do
    case Date.from_iso8601(day) do
      {:ok, date} ->
        {:ok, Date.to_iso8601(date)}

      {:error, _no_day} ->
        {:error, dgettext("errors", "is a day as year, month and day, such as 2026-12-02")}
    end
  end

  defp kept(%{kind: "choice", choices: choices}, value, _site_id) do
    if value in choices,
      do: {:ok, value},
      else:
        {:error,
         dgettext("errors", "is one of {$choices}",
           choices: Localized.list(choices, list_style: :or)
         )}
  end

  defp kept(%{kind: "link"}, "" <> address, _site_id) do
    case URI.new(address) do
      {:ok, %URI{scheme: "https", host: "" <> host}} when byte_size(host) > 2 ->
        short(address, @most_link)

      _no_address ->
        {:error,
         dgettext(
           "errors",
           "needs a web address that starts with https://, such as https://example.com"
         )}
    end
  end

  defp kept(%{kind: "file"}, "" <> typed, site_id) do
    wrong = dgettext("errors", "is not a file of the media library")

    case Ecto.UUID.cast(typed) do
      {:ok, id} -> here(Media, id, site_id, wrong)
      :error -> at_address(typed, site_id, wrong)
    end
  end

  defp kept(%{kind: "amount"}, value, site_id) do
    wanted = currency(site_id)

    case amount(value, wanted) do
      %Money{} = money ->
        if to_string(money.currency) == wanted and not Money.negative?(money),
          do: {:ok, Amount.kept(money)},
          else: no_amount(wanted)

      nil ->
        no_amount(wanted)
    end
  end

  defp kept(%{kind: "record", type_id: type_id}, "" <> typed, site_id) do
    of_type = Ash.Query.filter(TypeRecord, type_id == ^type_id)
    wrong = dgettext("errors", "is not a record of this type")

    case Ecto.UUID.cast(typed) do
      {:ok, id} ->
        here(of_type, id, site_id, wrong)

      :error ->
        of_type
        |> Ash.Query.filter(name == ^typed and is_nil(archived_at))
        |> the_one(site_id, wrong)
    end
  end

  defp kept(%{kind: kind} = field, value, site_id) when kind not in @own do
    with {:ok, plugin} <- Plugins.fetch(FieldKind, kind, site_id),
         {:ok, answer} <- Failure.guarded(plugin, :cast, [value, field, site_id]) do
      answered(answer)
    else
      _off_or_failed -> answered(nil)
    end
  end

  defp kept(_field, _value, _site_id),
    do: {:error, dgettext("errors", "is not a value of this kind")}

  defp answered({:ok, value}) when is_binary(value) or is_integer(value) or is_boolean(value),
    do: {:ok, value}

  defp answered({:error, "" <> sentence}), do: {:error, sentence}
  defp answered(_wrong), do: {:error, dgettext("errors", "cannot be checked right now")}

  defp translated(words, site_id) do
    known = Languages.site(site_id)

    words
    |> Enum.reduce_while(%{}, fn {code, said}, kept ->
      language = Language.known(to_string(code))

      case {language in known, trimmed(said)} do
        {false, _said} ->
          {:halt, {:error, dgettext("errors", "has a language this site does not have")}}

        {true, ""} ->
          {:cont, kept}

        {true, said} ->
          with_words(kept, language, short(said, @most_letters))
      end
    end)
    |> case do
      {:error, sentence} -> {:error, sentence}
      none when none == %{} -> {:ok, nil}
      kept -> {:ok, kept}
    end
  end

  defp with_words(kept, language, {:ok, said}), do: {:cont, Map.put(kept, language, said)}
  defp with_words(_kept, _language, error), do: {:halt, error}

  defp trimmed("" <> words), do: String.trim(words)
  defp trimmed(_none), do: ""

  defp short(words, most) do
    if String.length(words) <= most,
      do: {:ok, words},
      else: {:error, dgettext("errors", "has at most {$most} letters", most: most)}
  end

  defp plain_number(%Decimal{} = number), do: Decimal.to_string(number, :normal)
  defp plain_number(number) when is_float(number), do: to_string(number)
  defp plain_number(number), do: number

  defp fits?(number), do: Decimal.compare(number, @number.max) != :gt

  defp plainly(number), do: number |> Decimal.normalize() |> Decimal.to_string(:normal)

  defp no_number,
    do:
      {:error,
       dgettext("errors", "needs a number from 0 to 9,999,999, with two decimals at most")}

  defp amount("" <> typed, currency) do
    case Amount.read(typed, currency) do
      {:ok, money} -> money
      {:error, _unreadable} -> nil
    end
  end

  defp amount(number, currency) when is_integer(number), do: Amount.held({currency, number})
  defp amount(value, _currency), do: Amount.held(value)

  defp no_amount(currency),
    do: {:error, dgettext("errors", "needs an amount in {$currency}", currency: currency)}

  defp at_address(address, site_id, wrong) do
    path = "/" <> String.trim_leading(address, "/")
    paths = [path, String.trim_leading(path, "/")]

    Media
    |> Ash.Query.for_read(:read, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(relative_path in ^paths)
    |> the_one(site_id, wrong)
  end

  defp the_one(query, site_id, wrong) do
    query
    |> Ash.Query.select([:id])
    |> Ash.Query.limit(1)
    |> Ash.read_one!(tenant: site_id, authorize?: false, page: false)
    |> case do
      %{id: id} -> {:ok, id}
      nil -> {:error, wrong}
    end
  end

  defp here(of, id, site_id, wrong) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         {:ok, true} <-
           of |> Ash.Query.filter(id == ^id) |> Ash.exists(tenant: site_id, authorize?: false) do
      {:ok, id}
    else
      _not_here -> {:error, wrong}
    end
  end

  @doc """
  The value as a cell of a file has it, which an import can read again: a text in several languages as JSON, a file by its address,
  a record by its name.
  """
  @spec written(term(), %{String.t() => %{name: String.t(), href: String.t() | nil}}) ::
          String.t() | nil
  def written(nil, _names), do: nil
  def written(%{"amount" => amount}, _names), do: amount
  def written(%{} = words, _names), do: JSON.encode!(words)

  def written("" <> value, names) do
    case names do
      %{^value => %{href: href, name: name}} -> href || name
      _words -> value
    end
  end

  def written(value, _names), do: to_string(value)

  @doc """
  The value as a person reads it, nil for none. `language` is theirs: a text with no words in it is said in the first language
  of the site that has some. A file and a record are named by `names`
  (`MishkaCommerce.Custom.Fields.names/3`).
  """
  @spec said(term(), map(), %{language: String.t(), site_id: String.t(), names: map()}) ::
          String.t() | nil
  def said(nil, _field, _reader), do: nil

  def said(%{} = words, %{kind: "text"}, reader),
    do: Enum.find_value([reader.language | Languages.site(reader.site_id)], &words[&1])

  def said(true, %{kind: "yes_no"}, _reader), do: gettext("Yes")
  def said(false, %{kind: "yes_no"}, _reader), do: gettext("No")

  def said("" <> number, %{kind: "number"}, _reader),
    do: number |> Decimal.new() |> Localized.number()

  def said("" <> day, %{kind: "date"}, _reader) do
    case Date.from_iso8601(day) do
      {:ok, date} -> Localized.date(date)
      {:error, _no_day} -> day
    end
  end

  def said("" <> choice, %{kind: "choice"} = field, reader),
    do: Field.choice(field, choice, reader.language)

  def said(value, %{kind: "amount"}, _reader) do
    with %Money{} = money <- Amount.held(value), do: Amount.words(money)
  end

  def said(id, %{kind: kind}, reader) when kind in ["file", "record"] do
    with %{name: name} <- reader.names[id], do: name
  end

  def said(value, %{kind: kind} = field, reader) when kind not in @own do
    with {:ok, plugin} <- Plugins.fetch(FieldKind, kind, reader.site_id),
         {:ok, "" <> words} <- Failure.guarded(plugin, :said, [value, field, reader.site_id]) do
      words
    else
      _off_or_failed -> nil
    end
  end

  def said("" <> words, _field, _reader), do: words
  def said(_another, _field, _reader), do: nil
end
