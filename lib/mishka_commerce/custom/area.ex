# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Area do
  @moduledoc "The custom area: custom fields and rules. What it adds to the extension (`MishkaCommerce.Area`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  @behaviour MishkaCommerce.Area

  alias MishkaCommerceWeb.Live.Admin.Dashboard.Fields

  @pages "/admin/dashboard/commerce"

  @impl true
  def routes(:admin) do
    [{:live, "/commerce/fields", Fields.Index, :index}]
  end

  def routes(_scope), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.fields",
        label: gettext_noop("Custom fields"),
        path: @pages <> "/fields",
        module: Fields.Index,
        parent: "commerce.extend",
        order: 10,
        permissions: ["admin:dashboard:commerce:extend"]
      }
    ]
  end

  @impl true
  def listeners, do: [MishkaCommerce.Custom.Rules]

  @impl true
  def topics, do: ["fields", "rules"]
end
