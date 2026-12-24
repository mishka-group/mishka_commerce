# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Area do
  @moduledoc """
  The io area: import and export. A run (`MishkaCommerce.Io.Run`) takes the rows of a list out as a file or brings them in, whichever
  page asked for it. It adds the formats CSV and JSON, the pages of the runs, how long a file is kept and how many rows it may have.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Io.{Formats, Lists}
  alias MishkaCommerce.Settings
  alias MishkaCommerceWeb.IoFileController
  alias MishkaCommerceWeb.Live.Admin.Dashboard.{Io, IoRun}

  @permission ["admin:dashboard:commerce:settings", "admin:api:commerce:settings"]

  @impl true
  def plugins, do: [Formats.Csv, Formats.Json]

  @impl true
  def topics, do: ["io"]

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/io", Io.Index, :index},
      {:live, "/commerce/io/:id", IoRun.Index, :show},
      {:get, "/commerce/io/:id/file", IoFileController, :show, private: %{accepts: :any}}
    ]
  end

  def routes(_type), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.io",
        label: gettext_noop("Imports and exports"),
        path: "/admin/dashboard/commerce/io",
        module: Io.Index,
        parent: "commerce",
        nav: false,
        mark: "commerce",
        permissions: Lists.permissions()
      },
      %{
        key: "commerce.io_run",
        label: gettext_noop("One import or export"),
        path: "/admin/dashboard/commerce/io/:id",
        module: IoRun.Index,
        parent: "commerce",
        nav: false,
        mark: "commerce",
        permissions: Lists.permissions()
      }
    ]
  end

  @impl true
  def settings do
    [
      Settings.define("commerce.io.most_rows", :integer,
        default: 100_000,
        min: 100,
        max: 1_000_000,
        permission: @permission,
        label: gettext_noop("The most rows of an import or export"),
        description:
          gettext_noop("A file with more is refused, so nobody fills the shop by mistake.")
      ),
      Settings.define("commerce.io.keep_days", :integer,
        default: 7,
        min: 1,
        max: 90,
        permission: @permission,
        label: gettext_noop("How many days a file is kept"),
        description:
          gettext_noop(
            "A file of customers or orders has personal data in it. After these days it is deleted, with what was wrong in it."
          )
      )
    ]
  end
end
