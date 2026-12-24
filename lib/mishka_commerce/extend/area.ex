# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Area do
  @moduledoc """
  The extend area: plugins, API keys and webhooks. What it adds to the extension is written here
  (`MishkaCommerce.Area`).
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Dev.SampleTax
  alias MishkaCommerce.Settings
  alias MishkaCommerceWeb.Live.Admin.Dashboard.{Developers, Extend, Module}

  @impl true
  def listeners, do: [MishkaCommerce.Extend.Telling]

  @impl true
  def plugins, do: SampleTax.modules()

  @impl true
  def samples, do: [SampleTax]

  @impl true
  def settings do
    [
      Settings.define("commerce.extend.webhooks", :integer,
        default: 10,
        min: 1,
        max: 100,
        group: "extend",
        label: gettext_noop("Webhooks this store may have"),
        description: gettext_noop("Each one is called for every event it listens to.")
      )
    ]
  end

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/extend", Extend.Index, :index},
      {:live, "/commerce/extend/:id", Module.Index, :index},
      {:live, "/commerce/developers", Developers.Index, :index}
    ]
  end

  def routes(_type), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.extend",
        label: gettext_noop("Extend"),
        path: "/admin/dashboard/commerce/extend",
        module: Extend.Index,
        parent: "commerce",
        order: 160,
        permissions: ["admin:dashboard:commerce:extend"]
      },
      %{
        key: "commerce.module",
        label: gettext_noop("One plugin"),
        path: "/admin/dashboard/commerce/extend/:id",
        module: Module.Index,
        parent: "commerce",
        nav: false,
        mark: "commerce.extend",
        permissions: ["admin:dashboard:commerce:extend"]
      },
      %{
        key: "commerce.developers",
        label: gettext_noop("Developers"),
        path: "/admin/dashboard/commerce/developers",
        module: Developers.Index,
        parent: "commerce.extend",
        order: 40,
        permissions: ["admin:dashboard:commerce:developer"]
      }
    ]
  end
end
