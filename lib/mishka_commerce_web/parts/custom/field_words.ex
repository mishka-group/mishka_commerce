# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Custom.FieldWords do
  @moduledoc "What the page Custom fields calls the records, the places and the kinds, and what its form offers (`MishkaCommerce.Custom.Field`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Custom.{Field, Kinds, RecordType}
  alias MishkaCommerce.Helpers.FormStore

  @doc "The kinds of record as the tabs name them."
  @spec records() :: [{atom(), String.t()}]
  def records, do: Enum.map(Field.records(), &{&1, record(&1)})

  @spec record(atom()) :: String.t()
  def record(:product), do: gettext("Products")
  def record(:variant), do: gettext("Variants")
  def record(:order), do: gettext("Orders")
  def record(:customer), do: gettext("Customers")
  def record(:collection), do: gettext("Collections")

  @doc "What a field of the records is for, in one line."
  @spec about(atom()) :: String.t()
  def about(:product) do
    gettext(
      "One value for the whole product. The team fills it in under \"Custom fields\" in the product editor."
    )
  end

  def about(:variant),
    do: gettext("One value for each variant, such as a batch or a date.")

  def about(:order), do: gettext("Filled in by the team on the page of the order.")
  def about(:customer), do: gettext("Kept with the customer, across all their orders.")

  def about(:collection),
    do: gettext("One value for a collection, such as a season or a line for its banner.")

  @doc "Where a field shows, as the records of `record` have it."
  @spec place(atom(), atom()) :: String.t()
  def place(:editor, record) when record in [:product, :variant], do: gettext("Product editor")
  def place(:editor, :order), do: gettext("Order page")
  def place(:editor, :customer), do: gettext("Customer page")
  def place(:editor, :collection), do: gettext("Collection editor")
  def place(:shop, record) when record in [:product, :variant], do: gettext("Shop page")
  def place(:shop, :order), do: gettext("Order page of the buyer")
  def place(:shop, :customer), do: gettext("Account page")
  def place(:shop, :collection), do: gettext("Collection page")
  def place(:mail, _record), do: gettext("Emails")
  def place(:filter, _record), do: gettext("Filters")
  def place(:api, _record), do: gettext("API")

  @doc "\"3 fields\"."
  @spec count(non_neg_integer()) :: String.t()
  def count(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} field}}\n* {{{$count} fields}}",
      count: count
    )
  end

  @doc "\"3 records\"."
  @spec records_count(non_neg_integer()) :: String.t()
  def records_count(0), do: gettext("No record yet")

  def records_count(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} record}}\n* {{{$count} records}}",
      count: count
    )
  end

  @doc "Nil while the plugin that brought the kind is off."
  @spec kind(map()) :: map() | nil
  def kind(%{kind: kind, site_id: site_id}),
    do: site_id |> Kinds.all() |> Enum.find(&(&1.key == kind))

  @doc "\"Glaze, Weight and 2 more\"."
  @spec named([map()]) :: String.t()
  def named(fields), do: fields |> Enum.map(& &1.name) |> Localized.list()

  ## The form of a field

  @doc "The records a new field can be of."
  @spec record_choices(map()) :: [{String.t(), String.t()}]
  def record_choices(_state),
    do: for({record, label} <- records(), do: {label, to_string(record)})

  @doc "The kinds a new field can be of. One that picks a record comes with its record type."
  @spec kind_choices(map()) :: [{String.t(), String.t()}]
  def kind_choices(state) do
    case FormStore.store(state) do
      nil ->
        []

      site_id ->
        for %{key: key, label: label, summary: summary} <- Kinds.all(site_id),
            key != "record",
            do: {"#{label}: #{summary}", key}
    end
  end

  @doc "Where a field of the picked records can show."
  @spec place_choices(map()) :: [{String.t(), String.t()}]
  def place_choices(state) do
    record =
      Enum.find(Field.records(), :product, &(to_string(&1) == to_string(value(state, :record))))

    Enum.map(Field.places(), &{place(&1, record), to_string(&1)})
  end

  defp value(%{form: %{data: %{record: record}}}, :record) when not is_nil(record), do: record
  defp value(state, field), do: FormStore.value(state, field)

  @doc "Whether the field of the form is a choice, whose choices are asked."
  @spec choice?(map()) :: boolean()
  def choice?(state), do: FormStore.value(state, :kind) == "choice"

  @doc "Whether a value of the field can be said in each language, in a site that has more than one."
  @spec translates?(map()) :: boolean()
  def translates?(state),
    do: FormStore.value(state, :kind) == "text" and other_languages(state) != []

  @doc "Whether the field has a name of its own. One of a record type has the name of the type."
  @spec named?(map()) :: boolean()
  def named?(%{form: %{data: %{type_id: "" <> _type}}}), do: false
  def named?(_state), do: true

  @doc "Whether the words of the field are asked in the other languages of the site."
  @spec words?(map()) :: boolean()
  def words?(state), do: named?(state) and languages(state) != []

  @doc "The other languages of the site, each with the choices that need words in it."
  @spec languages(map()) :: [map()]
  def languages(state) do
    choices = if choice?(state), do: FormStore.value(state, :choices) || [], else: []
    for {label, code} <- other_languages(state), do: %{label: label, code: code, choices: choices}
  end

  defp other_languages(state) do
    case FormStore.store(state) do
      nil -> []
      site_id -> for code <- tl(Languages.site(site_id)), do: {Languages.name(code), code}
    end
  end

  @doc "What \"Translated\" means in this store."
  @spec translated_help(map()) :: String.t()
  def translated_help(state) do
    names =
      case FormStore.store(state) do
        nil -> []
        site_id -> site_id |> Languages.site() |> Enum.map(&Languages.name/1)
      end

    gettext("A value for each language of the store: {$languages}.",
      languages: Localized.list(names)
    )
  end

  @doc "What the key is, for a new field."
  @spec key_help() :: String.t()
  def key_help do
    gettext(
      "Leave it empty to make it from the name. It never changes after saving, so the API, imports and the page builder can rely on it."
    )
  end

  ## The form of a record type

  @doc "The records that can pick one of a type."
  @spec picker_choices(map()) :: [{String.t(), String.t()}]
  def picker_choices(_state), do: Enum.map(RecordType.picked_on(), &{record(&1), to_string(&1)})

  @doc "The kinds a field of a record type can be of."
  @spec type_kinds(map()) :: [{String.t(), String.t()}]
  def type_kinds(state) do
    case FormStore.store(state) do
      nil -> []
      site_id -> site_id |> Kinds.in_a_type() |> Enum.map(&{&1.label, &1.key})
    end
  end

  ## The toasts

  @doc "What a save changed, such as \"Glaze is needed and shows in 3 places now.\"."
  @spec changed(map(), map()) :: String.t()
  def changed(before, %{name: name} = field) do
    case Enum.reject(differences(before, field), &is_nil/1) do
      [] -> gettext("Nothing changed in {$name}.", name: name)
      said -> gettext("{$name} {$what} now.", name: before.name, what: Localized.list(said))
    end
  end

  defp differences(before, field) do
    [
      before.name != field.name && gettext("is called {$name}", name: field.name),
      before.places != field.places && shows_in(length(field.places)),
      before.choices != field.choices && has_choices(length(field.choices)),
      before.needed != field.needed && needed(field.needed),
      before.translated != field.translated && translated(field.translated),
      before.texts != field.texts && gettext("has other words in the other languages")
    ]
    |> Enum.map(&(&1 || nil))
  end

  defp shows_in(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{shows in {$count} place}}\n* {{shows in {$count} places}}",
      count: count
    )
  end

  defp has_choices(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{has {$count} choice}}\n* {{has {$count} choices}}",
      count: count
    )
  end

  defp needed(true), do: gettext("is needed")
  defp needed(false), do: gettext("is no longer needed")
  defp translated(true), do: gettext("is translated")
  defp translated(false), do: gettext("is the same in every language")

  @doc "What is asked before a field is put away."
  @spec ask_archive(map()) :: keyword()
  def ask_archive(%{name: name, key: key, filled: %{has: has}}) do
    [
      title: gettext("Delete the field {$name}?", name: name),
      body:
        kept(has) <>
          " " <>
          gettext(
            "The key {$key} stops working in the API, in imports, in emails and on the shop pages.",
            key: key
          ),
      confirm_label: gettext("Delete the field"),
      tone: :danger
    ]
  end

  defp kept(0), do: gettext("No record holds a value in it.")

  defp kept(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{It leaves every form and page. {$count} record holds a value in it, and keeps it: bring the field back and it is there again.}}
      *   {{It leaves every form and page. {$count} records hold a value in it, and keep it: bring the field back and they are there again.}}\
      """,
      count: count
    )
  end

  @doc "What is asked before a field is deleted for good."
  @spec ask_erase(map()) :: keyword()
  def ask_erase(%{name: name, filled: %{has: has}}) do
    [
      title: gettext("Delete {$name} for good?", name: name),
      body:
        gettext(
          """
          .input {$count :number}
          .match $count
          0   {{No record holds a value in it. This cannot be taken back.}}
          one {{The value of {$count} record is deleted with it. This cannot be taken back.}}
          *   {{The values of {$count} records are deleted with it. This cannot be taken back.}}\
          """,
          count: has
        ),
      confirm_label: gettext("Delete for good"),
      tone: :danger
    ]
  end
end
