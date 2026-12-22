# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Area do
  @moduledoc """
  The buyers area: customers, their addresses, consent, notes, tags and store credit, with the pages Customers
  and One customer; and the segments with their page. Privacy requests are added by their lane.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCoreWeb.DownloadController
  alias MishkaCommerce.Buyers.SegmentFile
  alias MishkaCommerceWeb.Live.Admin.Dashboard.{Customer, Customers, Segments}

  @names ["admin:dashboard:commerce:customer"]

  @impl true
  def plugins, do: [MishkaCommerce.Buyers.Activity]

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/customers", Customers.Index, :index},
      {:live, "/commerce/customers/:id", Customer.Index, :index},
      {:live, "/commerce/segments", Segments.Index, :index},
      DownloadController.route(
        "/commerce/segments/:id/buyers",
        SegmentFile,
        {SegmentFile, :file}
      )
    ]
  end

  def routes(_type), do: []

  @impl true
  def samples, do: [MishkaCommerce.Buyers.Samples, MishkaCommerce.Buyers.SegmentSamples]

  @impl true
  def topics, do: ["customers", "segments"]

  @impl true
  def menu do
    [
      %{
        key: "commerce.customers",
        label: gettext_noop("Customers"),
        path: "/admin/dashboard/commerce/customers",
        module: Customers.Index,
        parent: "commerce",
        order: 90,
        permissions: @names
      },
      %{
        key: "commerce.customer",
        label: gettext_noop("One customer"),
        path: "/admin/dashboard/commerce/customers/:id",
        module: Customer.Index,
        parent: "commerce",
        nav: false,
        mark: "commerce.customers",
        permissions: @names
      },
      %{
        key: "commerce.segments",
        label: gettext_noop("Segments"),
        path: "/admin/dashboard/commerce/segments",
        module: Segments.Index,
        parent: "commerce.customers",
        order: 95,
        permissions: @names
      }
    ]
  end
end
