# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Changes.Asked do
  @moduledoc """
  Checks what a person asks a run for (`MishkaCommerce.Io.Run`), and keeps the file they brought: the list is one they may open, the
  format and the source are on for the store, and the file is one Commerce can read and not too large.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Io.{Files, Formats, Lists, Sources}
  alias MishkaCommerce.Settings

  @impl true
  def change(changeset, _opts, %{actor: person}) do
    changeset
    |> Changeset.before_action(&asked(&1, person))
    |> Changeset.after_action(&kept/2)
  end

  defp asked(%{tenant: site_id} = changeset, person) do
    keep_until = DateTime.add(DateTime.utc_now(), Files.keep_days(site_id), :day)
    changeset = Changeset.force_change_attribute(changeset, :keep_until, keep_until)

    with {:ok, map} <- changeset |> value(:list) |> Lists.fetch(),
         true <- Lists.open_to?(map, person) do
      by_task(value(changeset, :task), map, changeset)
    else
      _not_theirs -> refused(changeset, :list, dgettext("errors", "is not a list you may open"))
    end
  end

  defp by_task(:export, map, %{tenant: site_id} = changeset) do
    names = for column <- map.columns(site_id), do: column.name

    cond do
      Formats.fetch(value(changeset, :format), site_id) == :error ->
        refused(changeset, :format, dgettext("errors", "is not a format of this store"))

      value(changeset, :columns) -- names != [] ->
        refused(changeset, :columns, dgettext("errors", "has a column this list does not have"))

      true ->
        changeset
    end
  end

  defp by_task(:import, map, changeset) do
    keys = ["id" | Enum.map(map.find_by(), &elem(&1, 1))]

    cond do
      not Lists.imports?(map) ->
        refused(changeset, :task, dgettext("errors", "cannot be brought in from a file"))

      value(changeset, :find_by) not in keys ->
        refused(
          changeset,
          :find_by,
          dgettext("errors", "is not a way to find a row of this list")
        )

      true ->
        from(value(changeset, :source), changeset)
    end
  end

  defp from("file", changeset) do
    with "" <> _path <- Changeset.get_argument(changeset, :path),
         {:ok, format} <- Formats.of_file(value(changeset, :file_name), changeset.tenant) do
      Changeset.force_change_attributes(changeset, %{source_format: format, fetched: true})
    else
      nil -> refused(changeset, :file, dgettext("errors", "is required"))
      :error -> refused(changeset, :file, Formats.unknown(changeset.tenant))
    end
  end

  defp from("link", changeset) do
    if value(changeset, :link),
      do: changeset,
      else: refused(changeset, :link, dgettext("errors", "is required"))
  end

  defp from(source, %{tenant: site_id} = changeset) do
    case Sources.fetch(source, value(changeset, :list), site_id) do
      {:ok, _plugin} -> changeset
      :error -> refused(changeset, :source, dgettext("errors", "is not there any more"))
    end
  end

  defp kept(%{arguments: %{path: "" <> path}}, %{source: "file", task: :import} = run) do
    case Files.take(run, path) do
      {:ok, bytes} -> {:ok, %{run | bytes: bytes}}
      {:error, sentence} -> {:error, wrong(:file, sentence)}
    end
  end

  defp kept(_changeset, run), do: {:ok, run}

  defp value(changeset, name), do: Changeset.get_attribute(changeset, name)

  defp refused(changeset, field, sentence),
    do: Changeset.add_error(changeset, wrong(field, sentence))

  defp wrong(field, sentence),
    do: Ash.Error.Changes.InvalidAttribute.exception(field: field, message: sentence)

  @doc "The most rows one run of the store takes."
  @spec most_rows(String.t()) :: pos_integer()
  def most_rows(site_id), do: Settings.get("commerce.io.most_rows", site_id)
end
