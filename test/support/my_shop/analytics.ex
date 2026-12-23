# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Analytics do
  @moduledoc "Counts the visits of the product pages with a service of its own."

  use MishkaCommerce.Plugin.Tag,
    key: "my_shop.analytics",
    label: "Analytics tag",
    summary: "Counts the visits of your products.",
    purpose: "analytics"

  @impl true
  def script(%{kind: "commerce:product", site_id: site_id}),
    do: %{src: "https://stats.example.com/tag.js", data: %{"store" => site_id}}

  def script(_page), do: nil
end
