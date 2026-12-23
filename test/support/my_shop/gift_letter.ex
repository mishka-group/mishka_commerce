# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.GiftLetter do
  @moduledoc "A letter to put in the parcel of an order."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.OrderDocument,
    key: "my_shop.gift_letter",
    label: "Gift letter",
    summary: "A letter to put in the parcel.",
    icon: "gift"

  @impl true
  def of(%{id: id, test: false}, _site_id) do
    [
      %{
        title: gettext("Gift letter"),
        note: gettext("To print and put in the parcel"),
        path: "/admin/my_shop/letters/" <> id
      }
    ]
  end

  def of(_test_order, _site_id), do: []
end
