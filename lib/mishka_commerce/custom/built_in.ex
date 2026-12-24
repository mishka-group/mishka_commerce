# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.BuiltIn do
  @moduledoc """
  What a store does by itself without a rule of its own: every setting of an area that is on or off
  (`c:MishkaCommerce.Area.settings/0`), gathered for the page Rules with the page each one lives on. It is the same setting there and here,
  read and saved by `MishkaCommerce.Settings`, so both always agree.

  An area with a new switch needs nothing here. A new area with switches needs a line in `@pages`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Settings, as: CoreSettings
  alias MishkaCommerce.{Delivery, Mail, Offers, Orders, Pay, Settings, Stock, Store, Storefront}

  @home "/admin/dashboard/commerce/"
  @pages [
    {Orders.Area, "receipt", "settings"},
    {Stock.Area, "layers", "settings"},
    {Delivery.Area, "truck", "shipping"},
    {Pay.Area, "card", "payments"},
    {Offers.Area, "percent", "discounts"},
    {Mail.Area, "mail", "emails"},
    {Storefront.Area, "store", "storefront"},
    {Store.Area, "globe", "languages"}
  ]

  @typedoc "The switches of one area, and where they are set."
  @type group :: %{
          name: String.t(),
          icon: String.t(),
          path: String.t(),
          page: String.t(),
          rows: [%{key: String.t(), label: String.t(), help: String.t() | nil, on: boolean()}]
        }

  @doc "The switches of the store, by the area they belong to."
  @spec groups(String.t()) :: [group()]
  def groups(site_id) do
    for {area, icon, page} <- @pages, rows = rows(area, site_id), rows != [] do
      %{name: name(area), icon: icon, path: @home <> page, page: page(page), rows: rows}
    end
  end

  defp rows(area, site_id) do
    for %{type: :boolean, key: key} = setting <- area.settings() do
      %{
        key: key,
        label: CoreSettings.text(setting.label),
        help: CoreSettings.text(setting.description),
        on: Settings.get(key, site_id) == true
      }
    end
  end

  @doc "The switch `key` of the groups with its page, or nil."
  @spec find([group()], String.t()) :: map() | nil
  def find(groups, key) do
    Enum.find_value(groups, fn %{rows: rows, page: page} ->
      with %{} = row <- Enum.find(rows, &(&1.key == key)), do: Map.put(row, :page, page)
    end)
  end

  defp name(Orders.Area), do: gettext("Orders")
  defp name(Stock.Area), do: gettext("Stock")
  defp name(Delivery.Area), do: gettext("Sending")
  defp name(Pay.Area), do: gettext("Payments")
  defp name(Offers.Area), do: gettext("Discounts")
  defp name(Mail.Area), do: gettext("Emails")
  defp name(Storefront.Area), do: gettext("Storefront")
  defp name(Store.Area), do: gettext("Languages")

  defp page("settings"), do: gettext("Settings")
  defp page("shipping"), do: gettext("Shipping")
  defp page("payments"), do: gettext("Payments")
  defp page("discounts"), do: gettext("Discounts")
  defp page("emails"), do: gettext("Emails")
  defp page("storefront"), do: gettext("Storefront")
  defp page("languages"), do: gettext("Languages and currencies")
end
