# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Maps.Fields do
  @moduledoc """
  The fields a store added to its records, one a row, so another store can have the same before their values come. One is found by its
  id, else by its key. The key and the kind of a field stay as they are.

  The field of a record type comes with that type, so it is taken out and not brought in.
  """

  @behaviour MishkaCommerce.Io.Mapping

  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCommerce.Io.Cells, only: [joined: 1, json: 1, plain: 1]
  import MishkaCommerce.Io.Mapping, only: [column: 2, column: 3]

  require Ash.Query

  alias MishkaCommerce.Custom.Field
  alias MishkaCommerce.Io.{Cells, Same, Wrong}

  @impl true
  def key, do: "fields"

  @impl true
  def label, do: gettext("Fields")

  @impl true
  def permissions, do: ["admin:dashboard:commerce:extend", "admin:api:commerce:extend"]

  @impl true
  def find_by, do: [{gettext("Key"), "key"}]

  @impl true
  def columns(_site_id) do
    [
      column("id", gettext("Id")),
      column("key", gettext("Key")),
      column("record", gettext("On")),
      column("name", gettext("Name")),
      column("kind", gettext("Kind")),
      column("choices", gettext("Choices")),
      column("places", gettext("Shows in")),
      column("needed", gettext("Needed"), :yes_no),
      column("translated", gettext("In each language"), :yes_no),
      column("texts", gettext("Words in other languages"))
    ]
  end

  @impl true
  def query(%{opts: opts}),
    do: Field |> Ash.Query.for_read(:read, %{}, opts) |> Ash.Query.filter(is_nil(archived_at))

  @impl true
  def rows(fields, _scope) do
    for field <- fields do
      [
        %{
          "id" => field.id,
          "key" => field.key,
          "record" => plain(field.record),
          "name" => field.name,
          "kind" => field.kind,
          "choices" => joined(field.choices),
          "places" => joined(Enum.map(field.places, &to_string/1)),
          "needed" => Cells.yes_no(field.needed),
          "translated" => Cells.yes_no(field.translated),
          "texts" => json(field.texts)
        }
      ]
    end
  end

  @impl true
  def find([%{cells: cells}], %{run: %{find_by: by}} = scope),
    do: {:ok, Enum.find_value(Enum.uniq([by, "id", "key"]), &by(&1, cells, scope))}

  defp by("id", %{"id" => id}, scope),
    do: if(id = Cells.id(id), do: one(Ash.Query.filter(Field, id == ^id), scope))

  defp by("key", %{"key" => key}, scope) do
    case String.trim(key) do
      "" -> nil
      key -> one(Ash.Query.filter(Field, key == ^key), scope)
    end
  end

  defp by(_column, _cells, _scope), do: nil

  defp one(query, %{opts: opts}),
    do:
      query
      |> Ash.Query.for_read(:read, %{}, opts)
      |> Ash.Query.filter(is_nil(archived_at))
      |> Ash.Query.limit(1)
      |> Ash.read_one!()

  @impl true
  def write([%{line: line, cells: cells}] = rows, field, %{opts: opts} = scope) do
    shown = if field, do: [field] |> rows(scope) |> hd() |> hd(), else: %{}
    said = cells |> Same.changed(shown, columns(nil)) |> Map.delete("id")

    cond do
      field && said == %{} ->
        {:ok, :same}

      is_nil(field) and String.trim(cells["kind"] || "") == "record" ->
        {:error,
         [
           {line, "kind",
            gettext(
              "This field comes with its record type. Make the type first, and it is there."
            )}
         ]}

      true ->
        with {:ok, attrs} <- Cells.read(said, line, kinds()),
             attrs = Map.reject(attrs, &unsaid?/1),
             {:ok, _field} <- save(field, attrs, rows, opts),
             do: {:ok, :done}
    end
  end

  defp unsaid?({name, value}), do: is_nil(value) and name != :name

  defp kinds do
    [
      {"key", :key, :text},
      {"record", :record, {:one_of, Field.records()}},
      {"name", :name, :text},
      {"kind", :kind, :text},
      {"choices", :choices, :list},
      {"places", :places, :list},
      {"needed", :needed, :yes_no},
      {"translated", :translated, :yes_no},
      {"texts", :texts, :json}
    ]
  end

  defp save(nil, attrs, rows, opts), do: attrs |> MishkaCommerce.add_field(opts) |> done(rows)

  defp save(_field, %{kind: _another}, [%{line: line}], _opts), do: stays(line, "kind")
  defp save(_field, %{record: _another}, [%{line: line}], _opts), do: stays(line, "record")
  defp save(_field, %{key: _another}, [%{line: line}], _opts), do: stays(line, "key")

  defp save(field, attrs, rows, opts),
    do: field |> MishkaCommerce.update_field(attrs, opts) |> done(rows)

  defp stays(line, column),
    do:
      {:error,
       [
         {line, column,
          gettext(
            "This cannot be changed, since the records have values in the field. Add another field."
          )}
       ]}

  defp done({:ok, record}, _rows), do: {:ok, record}
  defp done({:error, error}, rows), do: Wrong.of(error, rows)
end
