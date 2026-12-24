# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Changes.KeepRecord do
  @moduledoc """
  Checks what a record of a record type holds against the fields of its type, each value as a custom field's
  (`MishkaCommerce.Custom.Kinds.cast/3`). A new one stands at the end.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Custom.{Fields, RecordType, TypeRecord}

  @most 500

  @impl true
  def change(changeset, _opts, _context), do: Changeset.before_action(changeset, &checked/1)

  defp checked(%{valid?: false} = changeset), do: changeset

  defp checked(%{tenant: site_id} = changeset) do
    type_id = Changeset.get_attribute(changeset, :type_id)

    case Ash.get(RecordType, type_id, tenant: site_id, authorize?: false) do
      {:ok, %{archived_at: nil} = type} ->
        changeset |> values(type) |> placed(type)

      _another_store_or_gone ->
        wrong(changeset, :type_id, dgettext_noop("errors", "is not here any more"))
    end
  end

  defp values(%{tenant: site_id} = changeset, %{fields: fields}) do
    given = Changeset.get_attribute(changeset, :values)

    fields =
      Enum.map(fields, &%{key: &1["key"], name: &1["name"], kind: &1["kind"], needed: false})

    held = Map.take(changeset.data.values || %{}, Enum.map(fields, & &1.key))

    case Fields.cast(given, held, fields, site_id, false) do
      {:ok, kept} ->
        Changeset.force_change_attribute(changeset, :values, kept)

      {:error, wrong} ->
        Enum.reduce(wrong, changeset, fn {_key, sentence}, changeset ->
          wrong(changeset, :values, sentence)
        end)
    end
  end

  defp placed(%{action_type: :create, tenant: site_id} = changeset, %{id: type_id}) do
    count =
      TypeRecord
      |> Ash.Query.filter(type_id == ^type_id)
      |> Ash.count!(tenant: site_id, authorize?: false)

    if count < @most,
      do: Changeset.force_change_attribute(changeset, :position, count),
      else:
        wrong(
          changeset,
          :name,
          dgettext_noop("errors", "is one too many: a type has at most 500 records")
        )
  end

  defp placed(changeset, _type), do: changeset

  defp wrong(changeset, field, message),
    do: Changeset.add_error(changeset, field: field, message: message)
end
