# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.TextsExport do
  @moduledoc "The words of a store's emails as a CSV file, a line for each email in each language of the shop. Nothing of a buyer is in it."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Helpers.Csv
  alias MishkaCommerce.Mail.{Kind, Templates}
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerceWeb.Parts.Emails.Cells

  @columns ~w(email language heading text state)

  @doc "The columns, `{label, name}` each."
  @spec columns() :: [{String.t(), String.t()}]
  def columns, do: Enum.map(@columns, &{label(&1), &1})

  @doc "The file of a store, with `wanted` of the columns, or all of them for `nil`."
  @spec file(String.t(), [String.t()] | nil) :: String.t()
  def file(site_id, wanted) do
    columns = Enum.filter(@columns, &(&1 in (wanted || @columns)))
    changed = Templates.all(site_id)

    rows =
      for kind <- Kind.all(site_id), language <- ShopLanguages.shown(site_id) do
        words = Templates.written(kind, changed[kind.key], language, site_id)
        Enum.map(columns, &value(&1, kind, language, words))
      end

    Csv.text(Enum.map(columns, &label/1), rows)
  end

  defp value("email", kind, _language, _words), do: Cells.words(kind.label)
  defp value("language", _kind, language, _words), do: Languages.name(language)
  defp value("heading", _kind, _language, words), do: words && words.heading
  defp value("text", _kind, _language, words), do: words && words.text
  defp value("state", _kind, _language, nil), do: gettext("Not written")
  defp value("state", _kind, _language, %{source: :own}), do: gettext("Your text")
  defp value("state", _kind, _language, %{source: :translations}), do: gettext("Translations")
  defp value("state", _kind, _language, _english), do: gettext("English text")

  defp label("email"), do: gettext("Email")
  defp label("language"), do: gettext("Language")
  defp label("heading"), do: gettext("Heading")
  defp label("text"), do: gettext("Text")
  defp label("state"), do: gettext("Whose text")
end
