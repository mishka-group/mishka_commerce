# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Area do
  @moduledoc """
  The catalogue area: products with their texts, options, variants, photos and sets, and collections, with the pages
  Products and One product. The product editor and Collections come with their own lanes.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  @catalogue ["admin:dashboard:commerce:catalogue"]

  @impl true
  def plugins, do: [MishkaCommerce.Catalogue.Hooks.ProductTexts]

  @impl true
  def samples, do: [MishkaCommerce.Catalogue.Samples]

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/products", MishkaCommerceWeb.Live.Admin.Dashboard.Products.Index,
       :index},
      {:get, "/commerce/products/export", MishkaCommerceWeb.ProductExportController, :show,
       private: %{accepts: :any}},
      {:live, "/commerce/products/:id", MishkaCommerceWeb.Live.Admin.Dashboard.Product.Index,
       :show}
    ]
  end

  def routes(_type), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.products",
        label: gettext_noop("Products"),
        path: "/admin/dashboard/commerce/products",
        module: MishkaCommerceWeb.Live.Admin.Dashboard.Products.Index,
        parent: "commerce",
        order: 30,
        count_label: gettext_noop("Live products"),
        permissions: @catalogue
      },
      %{
        key: "commerce.product",
        label: gettext_noop("Product"),
        path: "/admin/dashboard/commerce/products",
        module: MishkaCommerceWeb.Live.Admin.Dashboard.Product.Index,
        nav: false,
        mark: "commerce.products",
        permissions: @catalogue
      }
    ]
  end
end
