# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.Weightless do
  @moduledoc """
  The banner of Shipping and of a zone that names the products with no weight, where a price goes by the weight: no such
  price is offered for a cart with one of them, since none is made up (`MishkaCommerce.Delivery.unweighed/1`).
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCmsCore.Helpers, only: [path: 2]

  alias MishkaCommerce.Delivery
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Shared.Pages

  @doc "The products to name while one of `rates` or a courier goes by the weight, or nil when there is nothing to say."
  @spec find([map()], String.t()) :: Delivery.unweighed() | nil
  def find(rates, site_id) do
    if Delivery.by_weight?(rates, site_id) do
      case Delivery.unweighed(site_id) do
        %{count: 0} -> nil
        found -> found
      end
    end
  end

  attr(:found, :any, required: true, doc: "what `find/2` answers")
  attr(:socket, :any, required: true)
  attr(:testid, :string, required: true)

  @spec banner(map()) :: Phoenix.LiveView.Rendered.t()
  def banner(assigns) do
    ~H"""
    <Components.banner :if={@found} tone={:warn} title={said(@found)} testid={@testid}>
      {gettext(
        "A buyer with one of them in the cart is offered no price that goes by the weight, and no courier is asked. Each name below opens the box of its weight."
      )}
      <span class="mt-1 flex flex-wrap gap-x-3 gap-y-1">
        <.link
          :for={product <- @found.products}
          navigate={
            path(@socket, Pages.path("/commerce/products/:id/edit", id: product.id) <> "?at=weight")
          }
          class="inline-flex min-h-6 items-center font-bold max-[640px]:min-h-11 text-[#4f4bcc] [overflow-wrap:anywhere] underline"
        ><bdi>{product.name}</bdi></.link>
        <span :if={@found.count > length(@found.products)}>
          {gettext("and {$count} more", count: @found.count - length(@found.products))}
        </span>
      </span>
    </Components.banner>
    """
  end

  defp said(%{count: count}) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} product has no weight}}\n* {{{$count} products have no weight}}",
      count: count
    )
  end
end
