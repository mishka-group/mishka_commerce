# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.SizeGuide do
  @moduledoc "Says how to find the right size, on any page."

  use MishkaCommerce.Plugin.Block,
    key: "my_shop.size_guide",
    label: "Size guide",
    summary: "Says how to find the right size.",
    icon: "layers",
    component: "my-shop-size-guide"

  @impl true
  def source do
    %{
      attrs: [
        %{
          name: "text",
          type: "string",
          default: "Measure around your chest.",
          doc: "What it says."
        }
      ],
      template: ~S|<p class="text-body dark:text-body-dark">{@text}</p>|
    }
  end
end
