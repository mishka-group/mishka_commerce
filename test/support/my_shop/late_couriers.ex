# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.LateCouriers do
  @moduledoc "Says when a courier did not come for the parcels."

  use MishkaCommerce.Plugin.Need,
    key: "my_shop.late_couriers",
    label: "Late couriers",
    summary: "Says when a courier did not come for the parcels.",
    permissions: ["admin:dashboard:commerce:delivery"]

  @impl true
  def lines(user) do
    [
      %{
        id: "late",
        title: "A courier did not come",
        count: late(user.site_id),
        detail: "Your parcels still wait at the door.",
        icon: "truck",
        tone: :warn,
        priority: 30,
        link: "/admin/dashboard/my_shop/couriers"
      }
    ]
  end

  defp late(_site_id), do: 1
end
