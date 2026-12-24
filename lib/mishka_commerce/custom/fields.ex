# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Fields do
  @moduledoc """
  The custom fields of a store as every form, page, file and API reads them, and what a record has in them.

      Fields.of(:product, site_id)
      #=> [%Field{key: "custom.glaze", name: "Glaze", kind: "choice"}, ...]

      Fields.shown([product], :product, :shop, site_id, "fa")
      #=> %{product.id => [%{key: "custom.glaze", name: "لعاب", kind: "choice", value: "Oat", said: "جو"}]}

  A field that is archived, or whose kind is of a plugin that is off, is in none of them.

  It reads as the system: which fields a store has is part of drawing its shop, and what a visitor gets is what the store put on
  the shop (`shown/5` with `:shop`) and nothing else.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias AshPostgres.DataLayer.Info
  alias MishkaCmsCore.Runtime.{Languages, Media}
  alias MishkaCommerce.Custom.{Carriers, Field, FieldValue, Kinds, TypeRecord}

  @typedoc "What a record has in one field, as a page or the API shows it."
  @type shown :: %{
          key: String.t(),
          name: String.t(),
          kind: String.t(),
          value: term(),
          said: String.t() | nil,
          href: String.t() | nil
        }

  @doc "The fields of a kind of record, in their order, with `place` only those that show there."
  @spec of(atom(), String.t(), atom() | nil) :: [Field.t()]
  def of(record, site_id, place \\ nil) do
    site_id
    |> all()
    |> Enum.filter(&(&1.record == record and (is_nil(place) or place in &1.places)))
  end

  @doc "Every field the store has now, in their order within each kind of record."
  @spec all(String.t()) :: [Field.t()]
  def all(site_id) do
    Field
    |> Ash.Query.filter(is_nil(archived_at))
    |> Ash.Query.sort(position: :asc, id: :asc)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> there(site_id)
  end

  defp there(fields, site_id) do
    known =
      fields |> Enum.map(& &1.kind) |> Enum.uniq() |> Map.new(&{&1, Kinds.known?(&1, site_id)})

    Enum.filter(fields, &known[&1.kind])
  end

  @doc "Runs `fun` while nobody else changes the fields or the record types of the store. Inside a transaction."
  @spec alone(String.t(), (-> answer)) :: answer when answer: term()
  def alone(site_id, fun) do
    Info.repo(Field, :mutate).query!(
      "SELECT pg_advisory_xact_lock(hashtextextended($1, 0))",
      ["fields:" <> site_id]
    )

    fun.()
  end

  @doc """
  What a record keeps after a save: `held` with `given` over it, every value checked. A key with nothing in it is taken out, one
  that is left out stays as it is. `whole?` also asks for each field that needs a value.

  The errors are sentences that name the field, by its key.
  """
  @spec cast(map(), map(), [Field.t()], String.t(), boolean()) ::
          {:ok, map()} | {:error, [{String.t(), String.t()}]}
  def cast(given, held, fields, site_id, whole?) do
    given = Map.new(given, fn {key, value} -> {to_string(key), value} end)
    changed = Map.reject(given, fn {key, value} -> Map.fetch(held, key) == {:ok, value} end)
    by_key = Map.new(fields, &{&1.key, &1})

    {kept, wrong} =
      Enum.reduce(changed, {held, []}, fn {key, value}, {kept, wrong} ->
        case one(value, by_key[key], site_id) do
          {:ok, nil} -> {Map.delete(kept, key), wrong}
          {:ok, value} -> {Map.put(kept, key, value), wrong}
          {:error, sentence} -> {kept, [{key, sentence} | wrong]}
        end
      end)

    missing = if whole?, do: missing(kept, fields, wrong), else: []
    if wrong == [] and missing == [], do: {:ok, kept}, else: {:error, wrong ++ missing}
  end

  defp one(nil, nil, _site_id), do: {:ok, nil}

  defp one(_value, nil, _site_id),
    do: {:error, dgettext("errors", "This store has no such field.")}

  defp one(value, field, site_id) do
    case Kinds.cast(value, field, site_id) do
      {:ok, value} -> {:ok, value}
      {:error, wrong} -> {:error, "#{field.name} #{wrong}."}
    end
  end

  defp missing(kept, fields, wrong) do
    for %{needed: true, key: key, name: name} <- fields,
        not is_map_key(kept, key),
        not List.keymember?(wrong, key, 0),
        do: {key, dgettext("errors", "{$name} is needed: give it a value.", name: name)}
  end

  @doc """
  What each of `records` has in the fields that show at `place`, by the record's id. A field with no value is left out, and so is
  one that was never read. As many queries for one record as for a hundred.
  """
  @spec shown([map()], atom(), atom() | nil, String.t(), String.t()) :: %{String.t() => [shown()]}
  def shown(records, record, place, site_id, language) do
    fields = of(record, site_id, place)
    names = names(records, fields, site_id)
    reader = %{language: language, site_id: site_id, names: names}

    Map.new(records, fn %{id: id, custom: held} ->
      {id, Enum.flat_map(fields, &one_shown(&1, held, reader))}
    end)
  end

  @doc """
  What a visitor reads of the records `ids`: the fields the store put on the shop, in `language`, or in the main one of the site.
  The whole `custom` of a record is read as the system and stays here.
  """
  @spec on_shop(atom(), [String.t()], String.t(), String.t() | nil) :: %{
          String.t() => [shown()]
        }
  def on_shop(record, ids, site_id, language) do
    if ids == [] or of(record, site_id, :shop) == [] do
      %{}
    else
      record
      |> Carriers.resource()
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.select([:id, :custom])
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> shown(record, :shop, site_id, language || Languages.primary(site_id))
    end
  end

  defp one_shown(%{key: key, kind: kind} = field, %{} = held, reader) do
    case Kinds.said(held[key], field, reader) do
      nil ->
        []

      said ->
        [
          %{
            key: key,
            name: Field.name(field, reader.language),
            kind: kind,
            value: held[key],
            said: said,
            href: href(held[key], kind, reader)
          }
        ]
    end
  end

  defp one_shown(_field, _never_read, _reader), do: []

  defp href(id, "file", %{names: %{} = names}), do: get_in(names, [id, :href])
  defp href("" <> address, "link", _reader), do: address
  defp href(_value, _kind, _reader), do: nil

  @doc """
  The files and the records that `records` have in `fields`, by their ids: `%{name:, href:}`, the `href` of a file its path on the
  site.
  """
  @spec names([map()], [Field.t()], String.t()) :: %{
          String.t() => %{name: String.t(), href: String.t() | nil}
        }
  def names(records, fields, site_id) do
    Map.merge(
      named(Media, ids(records, fields, "file"), site_id),
      named(TypeRecord, ids(records, fields, "record"), site_id)
    )
  end

  defp ids(records, fields, kind) do
    for %{kind: ^kind, key: key} <- fields,
        %{custom: %{^key => id}} <- records,
        is_binary(id),
        uniq: true,
        do: id
  end

  defp named(_of, [], _site_id), do: %{}

  defp named(of, ids, site_id) do
    of
    |> Ash.Query.filter(id in ^ids)
    |> here(of)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Map.new(&{&1.id, %{name: &1.name, href: href(&1)}})
  end

  defp here(query, TypeRecord),
    do: query |> Ash.Query.select([:id, :name]) |> Ash.Query.filter(is_nil(archived_at))

  defp here(query, Media), do: Ash.Query.select(query, [:id, :name, :relative_path])

  defp href(%Media{relative_path: path}), do: "/" <> String.trim_leading(path, "/")
  defp href(_record), do: nil

  @doc "How many records have a value in each field, by the field's id: one grouped count."
  @spec filled(String.t()) :: %{String.t() => non_neg_integer()}
  def filled(site_id) do
    Field
    |> Ash.Query.select([:id])
    |> Ash.Query.aggregate(:filled, :count, :values)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Map.new(&{&1.id, &1.aggregates.filled})
  end

  @doc "How many records have a value in the field now."
  @spec filled_of(Field.t()) :: non_neg_integer()
  def filled_of(%{id: id, site_id: site_id}) do
    FieldValue
    |> Ash.Query.filter(field_id == ^id)
    |> Ash.count!(tenant: site_id, authorize?: false)
  end
end
