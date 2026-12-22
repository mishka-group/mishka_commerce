# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.TypeFirst do
  @moduledoc "Keeps a product with no type off the site."

  use MishkaCommerce.Plugin.Question,
    on: MishkaCommerce.Events.product_before_publish(),
    key: "my_shop.type_first",
    label: "A type before it goes live",
    summary: "Refuses to publish a product that has no type."

  use Gettext, backend: MishkaCmsCore.Gettext

  @impl true
  def ask(%{product: %{type: type}}, _site_id) when type in [nil, ""],
    do: {:refuse, gettext("Say what type it is.")}

  def ask(payload, _site_id), do: {:ok, payload}
end
