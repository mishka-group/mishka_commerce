# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.TabFile do
  @moduledoc "One line a row, a tab between the cells."

  use MishkaCommerce.Plugin.IoFormat,
    key: "my_shop.tab_file",
    label: "Text with tabs",
    summary: "One line a row, a tab between the cells.",
    extension: "tsv",
    content_type: "text/tab-separated-values"

  @impl true
  def open(columns), do: line(columns)

  @impl true
  def row(_columns, cells, _index), do: line(cells)

  defp line(cells), do: [Enum.map_intersperse(cells, "\t", &cell/1), "\n"]

  defp cell(text), do: text |> to_string() |> String.replace(~r/\s+/u, " ")
end
