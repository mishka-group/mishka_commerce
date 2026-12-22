# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.CatalogueJob do
  @moduledoc "Sends one product. It reads the product again, in its own store."

  use Oban.Worker, queue: :commerce_hooks, unique: [period: 60]

  @impl true
  def perform(%{args: %{"product_id" => id, "site_id" => site_id}}) do
    with {:ok, _product} <- MishkaCommerce.public_product(id, tenant: site_id), do: :ok
  end
end
