# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Storefront.Looks do
  @moduledoc """
  "How products look" on the page Storefront: the newest products of the store drawn as its shop draws them, so the seller sees
  what a choice does before a visitor does.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Media.Picture
  alias MishkaCommerceWeb.Components

  @doc "The looks of a card, as `MishkaCommerceWeb.Components.segmented/1` takes them."
  @spec cards() :: [map()]
  def cards do
    [
      %{value: "plain", label: gettext("Plain")},
      %{value: "framed", label: gettext("Framed")},
      %{value: "edge", label: gettext("Photo to the edge")}
    ]
  end

  @doc "The shapes of a photo."
  @spec photos() :: [map()]
  def photos do
    [
      %{value: "square", label: gettext("Square")},
      %{value: "tall", label: gettext("Tall")},
      %{value: "wide", label: gettext("Wide")}
    ]
  end

  attr(:items, :list, required: true, doc: "`MishkaCommerce.Storefront.Item` each")
  attr(:look, :map, required: true, doc: "`MishkaCommerce.Storefront.look/1`")

  @spec shelf(map()) :: Phoenix.LiveView.Rendered.t()
  def shelf(assigns) do
    ~H"""
    <p :if={@items == []} class="m-0 text-xs font-medium text-[#6f6d68]">
      {gettext("No product is on sale yet. The first ones are drawn here.")}
    </p>
    <div class="grid grid-cols-5 gap-2.5 max-[980px]:grid-cols-3 max-[640px]:grid-cols-2">
      <div
        :for={item <- @items}
        data-testid="commerce-look-card"
        class={["overflow-hidden rounded-xl bg-white", frame(@look.card)]}
      >
        <div class={["relative overflow-hidden bg-[#f6f5f2]", shape(@look.photo), corners(@look.card)]}>
          <Picture.picture
            :if={item.photo}
            media={item.photo.picture}
            alt=""
            sizes="200px"
            class="absolute inset-0 size-full object-cover"
          />
          <span
            :if={!item.photo}
            class="absolute inset-0"
          >
            <Components.swatch
              look={item.look}
              size={nil}
              icon_size={34}
              class="size-full rounded-none border-0"
            />
          </span>
        </div>
        <div class={(@look.card == "plain" && "px-0.5 pt-2") || "px-2 pt-2 pb-2"}>
          <div class="text-[11px] leading-tight font-bold text-[#17161a] [overflow-wrap:anywhere]">
            {item.name}
          </div>
          <div class="mt-0.5 text-[11px] leading-tight">
            <Components.money :if={item.price} money={item.price.amount} />
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp frame("framed"), do: "border border-[#ecebe6] p-2"
  defp frame("edge"), do: "border border-[#ecebe6]"
  defp frame(_plain), do: "border border-transparent"

  defp corners("edge"), do: nil
  defp corners(_others), do: "rounded-[10px]"

  defp shape("tall"), do: "aspect-[4/5]"
  defp shape("wide"), do: "aspect-[4/3]"
  defp shape(_square), do: "aspect-square"
end
