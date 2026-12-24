# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Changes.DefineType do
  @moduledoc """
  What a record type must be, and the fields that follow it (`does:` `:add`, `:save`, `:archive` or `:restore`): one of the kind
  `record` on each kind of record that picks one, made, renamed and put away in the type's own transaction.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Custom.Changes.Define
  alias MishkaCommerce.Custom.{Field, Fields, Key, Kinds, RecordType}

  @most 12

  @impl true
  def change(changeset, opts, _context) do
    does = opts[:does]
    changeset = if does in [:add, :save], do: changeset |> fields() |> picked(), else: changeset

    changeset
    |> Changeset.before_action(&keyed(&1, does))
    |> Changeset.after_action(fn _changeset, type -> followed(type) end)
  end

  defp site_id(changeset), do: changeset.tenant || Changeset.get_attribute(changeset, :site_id)

  defp fields(changeset) do
    given = Changeset.get_attribute(changeset, :fields) || []
    held = Map.new(changeset.data.fields || [], &{read(&1, :key), read(&1, :kind)})
    rows = Enum.map(given, &Map.new([:key, :name, :kind], fn part -> {part, read(&1, part)} end))
    kinds = changeset |> site_id() |> Kinds.in_a_type() |> Enum.map(& &1.key)

    case how_many(rows) || of_a_kind(rows, held, kinds) do
      nil -> Changeset.force_change_attribute(changeset, :fields, with_keys(rows, held))
      sentence -> wrong(changeset, sentence)
    end
  end

  defp how_many([]), do: dgettext_noop("errors", "needs at least one field")

  defp how_many(rows) do
    names = Enum.map(rows, &String.downcase(&1.name || ""))

    cond do
      length(rows) > @most -> dgettext_noop("errors", "has at most 12 fields")
      Enum.uniq(names) != names -> dgettext_noop("errors", "has two fields of one name")
      true -> nil
    end
  end

  defp of_a_kind(rows, held, kinds) do
    cond do
      Enum.any?(rows, &((&1.kind || "text") not in kinds)) ->
        dgettext_noop("errors", "has a field of a kind that is not there")

      Enum.any?(rows, &(is_map_key(held, &1.key) and held[&1.key] != &1.kind)) ->
        dgettext_noop(
          "errors",
          "cannot make a field another kind. Take it out and add a new one"
        )

      true ->
        nil
    end
  end

  defp read(row, part), do: Map.get(row, part) || Map.get(row, to_string(part))

  defp with_keys(rows, held) do
    {rows, _taken} =
      Enum.map_reduce(rows, Enum.map(held, fn {key, _kind} -> {key, nil} end), fn row, taken ->
        key = if is_map_key(held, row.key), do: row.key, else: new_key(row.name, taken)
        {%{"key" => key, "name" => row.name, "kind" => row.kind || "text"}, [{key, nil} | taken]}
      end)

    rows
  end

  defp new_key(name, taken),
    do:
      name
      |> Key.from(length(taken) + 1)
      |> String.replace_prefix("custom.", "")
      |> Define.free(taken)

  defp picked(changeset) do
    case Changeset.get_attribute(changeset, :picked_on) || [] do
      [] ->
        Changeset.add_error(changeset,
          field: :picked_on,
          message: dgettext_noop("errors", "needs at least one kind of record")
        )

      given ->
        in_order = Enum.filter(RecordType.picked_on(), &(&1 in given))
        Changeset.force_change_attribute(changeset, :picked_on, in_order)
    end
  end

  defp keyed(%{valid?: true} = changeset, :add) do
    site_id = site_id(changeset)

    Fields.alone(site_id, fn ->
      taken = Enum.flat_map([Field, RecordType], &keys(&1, site_id))
      made = changeset |> Changeset.get_attribute(:name) |> Key.from(length(taken) + 1)
      Changeset.force_change_attribute(changeset, :key, Define.free(made, taken))
    end)
  end

  defp keyed(changeset, _does) do
    Fields.alone(changeset.data.site_id || site_id(changeset), fn -> changeset end)
  end

  defp keys(of, site_id) do
    of
    |> Ash.Query.select([:key])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(&{&1.key, nil})
  end

  defp followed(%{id: id, site_id: site_id} = type) do
    held =
      Field
      |> Ash.Query.filter(type_id == ^id)
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Map.new(&{&1.record, &1})

    RecordType.picked_on()
    |> Enum.reduce_while(:ok, fn record, :ok ->
      case follow(held[record], record, type) do
        {:error, error} -> {:halt, {:error, error}}
        _done -> {:cont, :ok}
      end
    end)
    |> then(&with :ok <- &1, do: {:ok, type})
  end

  defp follow(nil, record, type) do
    if is_nil(type.archived_at) and record in type.picked_on do
      Field
      |> Changeset.for_create(
        :system_add,
        %{
          record: record,
          key: type.key,
          kind: "record",
          name: type.name,
          places: [:editor, :shop, :api],
          type_id: type.id,
          position: last(record, type.site_id)
        },
        tenant: type.site_id,
        authorize?: false
      )
      |> Ash.create()
    end
  end

  defp follow(field, record, type) do
    away =
      if record in type.picked_on,
        do: type.archived_at,
        else: field.archived_at || DateTime.utc_now()

    if field.name != type.name or field.archived_at != away do
      field
      |> Changeset.for_update(:system_follow, %{name: type.name, archived_at: away},
        tenant: type.site_id,
        authorize?: false
      )
      |> Ash.update()
    end
  end

  defp last(record, site_id) do
    Field
    |> Ash.Query.filter(record == ^record)
    |> Ash.max!(:position, tenant: site_id, authorize?: false)
    |> then(&if(&1, do: &1 + 1, else: 0))
  end

  defp wrong(changeset, message),
    do: Changeset.add_error(changeset, field: :fields, message: message)
end
