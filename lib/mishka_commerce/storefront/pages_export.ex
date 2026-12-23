# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.PagesExport do
  @moduledoc "The pages of the shop as a CSV file, a line for each page in each language the shop is shown in."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Helpers.Csv
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Storefront.ShopPage
  alias MishkaCommerceWeb.Parts.Storefront.PageRow

  @columns ~w(page address language blocks state title description)

  @doc "The columns, `{label, name}` each."
  @spec columns() :: [{String.t(), String.t()}]
  def columns, do: Enum.map(@columns, &{label(&1), &1})

  @doc "The file of a store, with `wanted` of the columns, or all of them for `nil`."
  @spec file(String.t(), map(), [String.t()] | nil) :: String.t()
  def file(site_id, actor, wanted) do
    columns = Enum.filter(@columns, &(&1 in (wanted || @columns)))

    rows =
      for language <- ShopLanguages.shown(site_id),
          row <- ShopPage.of(site_id, language, actor),
          do: Enum.map(columns, &value(&1, row))

    Csv.text(Enum.map(columns, &label/1), rows)
  end

  defp value("page", row), do: String.replace_prefix(row.id, "commerce:", "")
  defp value("address", row), do: row.path
  defp value("language", row), do: Languages.name(row.language)
  defp value("blocks", row), do: row |> PageRow.blocks() |> Enum.join(", ")
  defp value("state", %{state: :shown}), do: gettext("Shown")
  defp value("state", %{state: :stopped}), do: gettext("Not shown")
  defp value("state", _missing), do: gettext("Missing")
  defp value("title", row), do: row.title
  defp value("description", row), do: row.description

  defp label("page"), do: gettext("Page")
  defp label("address"), do: gettext("Address")
  defp label("language"), do: gettext("Language")
  defp label("blocks"), do: gettext("Blocks")
  defp label("state"), do: gettext("State")
  defp label("title"), do: gettext("Title")
  defp label("description"), do: gettext("Description")
end
