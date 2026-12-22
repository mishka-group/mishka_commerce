# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.TellTheCatalogue do
  @moduledoc "Sends each product that goes live to the shop's printed catalogue."

  use MishkaCommerce.Plugin.Notice,
    on: MishkaCommerce.Events.product_published(),
    key: "my_shop.tell_the_catalogue",
    label: "Printed catalogue",
    summary: "Adds a product to the printed catalogue once it is live."

  @impl true
  def heard(%{product: %{id: id}}, site_id) do
    %{"product_id" => id, "site_id" => site_id}
    |> MyShop.CatalogueJob.new()
    |> Oban.insert()
  end
end
