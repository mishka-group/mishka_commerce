# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.DropOff do
  @moduledoc "The buyer leaves it in a box near them."

  use MishkaCommerce.Plugin.ReturnWay,
    key: "my_shop.drop_off",
    label: "Drop it at a pickup box",
    summary: "The buyer leaves it in a box near them.",
    buyer_text: "Leave it in any of our boxes. You need no label.",
    icon: "box"

  @impl true
  def offered?(_site_id), do: true
end
