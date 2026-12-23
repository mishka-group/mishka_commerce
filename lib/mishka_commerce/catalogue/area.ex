# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Area do
  @moduledoc """
  The catalogue area: products with their texts, options, variants, photos and sets, and collections, with the pages
  Products, One product, the product editor, Collections and One collection.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCoreWeb.DownloadController
  alias MishkaCommerce.Catalogue.{CollectionFile, CollectionsFile}
  alias MishkaCommerce.Catalogue.Hooks.{CollectionTexts, ProductTexts}

  @catalogue ["admin:dashboard:commerce:catalogue"]

  @impl true
  def plugins, do: [ProductTexts, CollectionTexts]

  @impl true
  def samples, do: [MishkaCommerce.Catalogue.Samples, MishkaCommerce.Catalogue.CollectionSamples]

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/products", MishkaCommerceWeb.Live.Admin.Dashboard.Products.Index,
       :index},
      {:get, "/commerce/products/export", MishkaCommerceWeb.ProductExportController, :show,
       private: %{accepts: :any}},
      {:live, "/commerce/products/new", MishkaCommerceWeb.Live.Admin.Dashboard.ProductEdit.Index,
       :new},
      {:live, "/commerce/products/:id/edit",
       MishkaCommerceWeb.Live.Admin.Dashboard.ProductEdit.Index, :edit},
      {:live, "/commerce/products/:id", MishkaCommerceWeb.Live.Admin.Dashboard.Product.Index,
       :show},
      {:live, "/commerce/collections", MishkaCommerceWeb.Live.Admin.Dashboard.Collections.Index,
       :index},
      DownloadController.route(
        "/commerce/collections/export/:id",
        CollectionsFile,
        {CollectionsFile, :file}
      ),
      DownloadController.route(
        "/commerce/collections/:id/products",
        CollectionFile,
        {CollectionFile, :file}
      ),
      {:live, "/commerce/collections/:id",
       MishkaCommerceWeb.Live.Admin.Dashboard.Collection.Index, :show}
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
      },
      %{
        key: "commerce.product_edit",
        label: gettext_noop("Product editor"),
        path: "/admin/dashboard/commerce/products/new",
        module: MishkaCommerceWeb.Live.Admin.Dashboard.ProductEdit.Index,
        nav: false,
        mark: "commerce.products",
        permissions: @catalogue
      },
      %{
        key: "commerce.collections",
        label: gettext_noop("Collections"),
        path: "/admin/dashboard/commerce/collections",
        module: MishkaCommerceWeb.Live.Admin.Dashboard.Collections.Index,
        parent: "commerce.products",
        order: 10,
        permissions: @catalogue
      },
      %{
        key: "commerce.collection",
        label: gettext_noop("Collection"),
        path: "/admin/dashboard/commerce/collections",
        module: MishkaCommerceWeb.Live.Admin.Dashboard.Collection.Index,
        nav: false,
        mark: "commerce.collections",
        permissions: @catalogue
      }
    ]
  end
end
