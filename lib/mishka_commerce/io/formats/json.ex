# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Formats.Json do
  @moduledoc """
  A JSON file: a list with an object for each row, one a line. A cell is a text, a number, or nothing. A file somebody else wrote may
  be laid out in any way and have `true` and `false`, which are read as yes and no. A list or an object in a cell is read as its own
  JSON, as the columns that hold one write it.

  It is read an object at a time, so a file of any size is never held whole. The number of a row is its place in the list.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.IoFormat,
    key: "json",
    label: gettext_noop("JSON, for another program"),
    summary: gettext_noop("A list with an object for each row."),
    extension: "json",
    content_type: "application/json",
    priority: 20,
    always_on: true

  alias MishkaCommerce.Helpers.JsonList

  @longest 2_000_000

  @impl true
  def open(_columns), do: "["

  @impl true
  def row(columns, cells, index) do
    fields =
      columns
      |> Enum.zip(cells)
      |> Enum.map_intersperse(",", fn {name, cell} ->
        [JSON.encode!(name), ":", JSON.encode!(cell)]
      end)

    [if(index == 0, do: "\n{", else: ",\n{"), fields, "}"]
  end

  @impl true
  def close(_columns), do: "\n]\n"

  @impl true
  def read(pieces), do: pieces |> JsonList.objects(@longest) |> Stream.map(&row_of/1)

  defp row_of({line, {:stop, _why}}),
    do: {line, {:stop, gettext("The file is not a JSON list of rows, so it cannot be read.")}}

  defp row_of({line, text}) do
    case JSON.decode(text) do
      {:ok, %{} = row} -> {line, Map.new(row, fn {name, value} -> {name, cell(value)} end)}
      _broken -> {line, {:stop, gettext("Row {$line} is not written as JSON.", line: line)}}
    end
  end

  defp cell(nil), do: ""
  defp cell("" <> text), do: text
  defp cell(true), do: "yes"
  defp cell(false), do: "no"
  defp cell(number) when is_number(number), do: to_string(number)
  defp cell(more), do: JSON.encode!(more)
end
