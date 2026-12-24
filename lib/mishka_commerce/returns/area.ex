# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Area do
  @moduledoc "The returns area: what a buyer sends back, why, and what they get for it."

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Returns.{Hooks, Offer, Reasons, Rules, Ways}
  alias MishkaCommerceWeb.Live.Admin.Dashboard.Return
  alias MishkaCommerceWeb.Live.Admin.Dashboard.Returns, as: ReturnsPage

  @names ["admin:dashboard:commerce:return"]

  @impl true
  def plugins do
    [
      Reasons.Faulty,
      Reasons.Damaged,
      Reasons.NotAsDescribed,
      Reasons.Mistake,
      Reasons.ChangedMind,
      Reasons.TooLate,
      Ways.Label,
      Ways.Shop,
      Ways.Keep,
      Hooks.Needs
    ]
  end

  @impl true
  def words, do: Offer.words()

  @impl true
  def settings, do: Rules.settings()

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/returns", ReturnsPage.Index, :index},
      {:live, "/commerce/returns/:id", Return.Index, :index}
    ]
  end

  def routes(_type), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.returns",
        label: gettext_noop("Returns"),
        path: "/admin/dashboard/commerce/returns",
        module: ReturnsPage.Index,
        parent: "commerce.orders",
        order: 22,
        permissions: @names
      },
      %{
        key: "commerce.return",
        label: gettext_noop("One return"),
        path: "/admin/dashboard/commerce/returns/:id",
        module: Return.Index,
        parent: "commerce",
        nav: false,
        mark: "commerce.returns",
        permissions: @names
      }
    ]
  end
end
