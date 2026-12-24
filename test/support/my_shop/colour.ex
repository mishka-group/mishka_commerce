# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Colour do
  @moduledoc "A kind of custom field of a plugin: a colour. The example of `usage-rules/kinds.md`."

  use MishkaCommerce.Plugin.FieldKind,
    key: "my_shop.colour",
    label: "Colour",
    summary: "A colour of the shop, such as #5b57d6.",
    icon: "spark"

  @impl true
  def input(_field, _site_id), do: %{as: :text, placeholder: "#5b57d6", max: 7}

  @impl true
  def cast(value, _field, _site_id) do
    if is_binary(value) and value =~ ~r/\A#[0-9a-f]{6}\z/,
      do: {:ok, value},
      else: {:error, "needs a colour such as #5b57d6"}
  end

  @impl true
  def said(value, _field, _site_id), do: String.upcase(value)
end
