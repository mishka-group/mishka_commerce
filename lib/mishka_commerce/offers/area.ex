# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Area do
  @moduledoc """
  The offers area: discounts, their codes and what they gave, with the pages Discounts and One discount.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCoreWeb.DownloadController
  alias MishkaCommerce.{Offers, Settings}
  alias MishkaCommerce.Offers.CodeFile
  alias MishkaCommerceWeb.Live.Admin.Dashboard.{Discount, Discounts}

  @names ["admin:dashboard:commerce:discount"]

  @impl true
  def plugins, do: [Offers.Hooks.Needs]

  @impl true
  def topics, do: ["discounts"]

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/discounts", Discounts.Index, :index},
      {:live, "/commerce/discounts/:id", Discount.Index, :index},
      DownloadController.route("/commerce/discounts/:id/codes", CodeFile, {CodeFile, :file})
    ]
  end

  def routes(_type), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.discounts",
        label: gettext_noop("Discounts"),
        path: "/admin/dashboard/commerce/discounts",
        module: Discounts.Index,
        parent: "commerce",
        order: 110,
        permissions: @names
      },
      %{
        key: "commerce.discount",
        label: gettext_noop("One discount"),
        path: "/admin/dashboard/commerce/discounts/:id",
        module: Discount.Index,
        parent: "commerce",
        nav: false,
        mark: "commerce.discounts",
        permissions: @names
      }
    ]
  end

  @impl true
  def samples, do: [Offers.Samples]

  @impl true
  def settings do
    [
      Settings.define(Offers.with_free_delivery_key(), :boolean,
        default: true,
        permission: ["admin:api:commerce:discount" | @names],
        label: gettext_noop("A code counts on top of free delivery"),
        description: gettext_noop("Off: a cart that gets free delivery takes no code.")
      )
    ]
  end
end
