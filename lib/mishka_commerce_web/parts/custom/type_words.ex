# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Custom.TypeWords do
  @moduledoc "What the record types and their records say on the page Custom fields, and what their forms are handed."

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Custom.{Field, Fields, Kinds}
  alias MishkaCommerceWeb.Parts.Custom.FieldWords

  @new_for 86_400

  @doc "The card of a record type (`MishkaCommerceWeb.Parts.Custom.TypeCard`)."
  @spec entry(map(), map()) :: map()
  def entry(%{used: used} = type, _state) do
    %{
      name: type.name,
      key: type.key,
      new?:
        is_nil(type.archived_at) and
          DateTime.diff(DateTime.utc_now(), type.inserted_at) < @new_for,
      fields: Enum.map(type.fields, &chip(&1, kinds(type.site_id))),
      picked_on: Enum.map(type.picked_on, &FieldWords.record/1),
      picked: used.picked,
      of: used.of,
      said: picked(used)
    }
  end

  defp kinds(site_id), do: Map.new(Kinds.in_a_type(site_id), &{&1.key, &1.label})

  defp chip(%{"name" => name, "kind" => kind}, kinds),
    do: gettext("{$name} · {$kind}", name: name, kind: kinds[kind] || kind)

  defp picked(%{picked: picked, of: all}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} of {$all} picks one}}
      *   {{{$count} of {$all} pick one}}\
      """,
      count: picked,
      all: Localized.number(all)
    )
  end

  @doc "The line of a list with no record type."
  @spec empty() :: String.t()
  def empty do
    gettext(
      "Make one for anything several products share, such as a size chart: you write it once and every product picks it."
    )
  end

  @doc "What a type is asked before it is put away."
  @spec ask(map()) :: keyword()
  def ask(%{name: name, key: key, used: used}) do
    [
      title: gettext("Delete the record type {$name}?", name: name),
      body:
        kept(used.records) <>
          " " <>
          gettext("The key {$key} stops working in the API, in imports and on the shop pages.",
            key: key
          ),
      confirm_label: gettext("Delete the type"),
      tone: :danger
    ]
  end

  defp kept(0), do: gettext("It has no record yet.")

  defp kept(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{It leaves every form and page with its {$count} record. Bring it back and the record, and who picked it, are there again.}}
      *   {{It leaves every form and page with its {$count} records. Bring it back and the records, and who picked them, are there again.}}\
      """,
      count: count
    )
  end

  ## The records of one type

  @doc "A record in the drawer of its type (`MishkaCommerceWeb.Parts.Custom.RecordCard`)."
  @spec record(map(), map()) :: map()
  def record(%{type: type} = record, _state) do
    language = Gettext.get_locale(MishkaCmsCore.Gettext)

    rows =
      for %{field: field} <- asked(type) do
        reader = %{language: language, site_id: type.site_id, names: files(record, type)}
        %{name: field.name, said: Kinds.said(record.values[field.key], field, reader)}
      end

    %{name: record.name, away?: not is_nil(record.archived_at), rows: rows}
  end

  defp files(%{values: values}, type) do
    fields = for %{field: %{kind: "file"} = field} <- asked(type), do: field
    if fields == [], do: %{}, else: Fields.names([%{custom: values}], fields, type.site_id)
  end

  @doc "The line of a type with no record."
  @spec no_record() :: String.t()
  def no_record, do: gettext("Add the first one, then pick it on a product.")

  @doc "Whether the record is one a product can pick."
  @spec here?(map(), map()) :: boolean()
  def here?(record, _state), do: is_nil(record.archived_at)

  @doc "Whether the type or the record was put away."
  @spec away?(map(), map()) :: boolean()
  def away?(record, _state), do: not is_nil(record.archived_at)

  @doc "The records of one type."
  @spec of_type(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def of_type(query, type_id, _state), do: Ash.Query.filter(query, type_id == ^type_id)

  @doc "What the form of a record asks, by the fields of the type its page handed as `type:` in the defaults."
  @spec boxes(map()) :: [map()]
  def boxes(%{defaults: %{type: %{} = type}} = state) do
    held = held(state)
    for entry <- asked(type), do: %{entry | held: held[entry.field.key]}
  end

  def boxes(_state), do: []

  @doc "Whether the type of the form has fields."
  @spec boxes?(map()) :: boolean()
  def boxes?(state), do: boxes(state) != []

  defp held(%{form: %{data: %{values: %{} = values}}}), do: values
  defp held(_new), do: %{}

  defp asked(%{fields: fields, site_id: site_id}) do
    language = Gettext.get_locale(MishkaCmsCore.Gettext)

    for %{"key" => key, "name" => name, "kind" => kind} <- fields do
      field =
        struct(Field,
          key: key,
          name: name,
          kind: kind,
          texts: [],
          choices: [],
          needed: false,
          translated: false
        )

      %{field: field, input: Kinds.input(field, site_id, language), held: nil}
    end
  end

  @doc "The record form's `before_save` hook: a new one is of the type the page is about, whatever was sent."
  @spec about(map(), map()) :: map()
  def about(%{"form" => values} = params, %{mode: :create, defaults: %{type: %{id: id}}}),
    do: %{params | "form" => Map.put(values, "type_id", id)}

  def about(params, _state), do: params
end
