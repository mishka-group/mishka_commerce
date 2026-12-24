# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Storefront.BlockCard do
  @moduledoc """
  One block of the page builder (`MishkaCommerce.Storefront.BlockRow` in `MishkaCommerceWeb.Templates.Gallery`): a small drawing of
  its shape, its name, what it does and the pages it is on.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Parts

  @blocks %{
    "commerce-product-grid" =>
      {gettext_noop("Product grid"),
       gettext_noop("The newest products, those on sale, or a collection's"), "grid", :grid},
    "commerce-collection-list" =>
      {gettext_noop("Collection list"),
       gettext_noop("The collections with a photo each, as links to their pages"), "folder",
       :grid},
    "commerce-collection" =>
      {gettext_noop("Collection"), gettext_noop("The name of a collection and the line under it"),
       "folder", :list},
    "commerce-product" =>
      {gettext_noop("Product"), gettext_noop("One product with its photos, choices and price"),
       "box", :detail},
    "commerce-product-list" =>
      {gettext_noop("Product list"),
       gettext_noop("Every product, a collection's, or what was searched"), "list", :grid},
    "commerce-search-box" =>
      {gettext_noop("Shop search"), gettext_noop("A box that finds products"), "search", :list},
    "commerce-filters" =>
      {gettext_noop("Filters"), gettext_noop("Narrows a list by price, stock and options"),
       "filter", :list},
    "commerce-related-products" =>
      {gettext_noop("Related products"), gettext_noop("What goes with the product of the page"),
       "layers", :grid},
    "commerce-currency-pick" =>
      {gettext_noop("Currency pick"), gettext_noop("The money a visitor reads prices in"), "coin",
       :list},
    "commerce-policy-links" =>
      {gettext_noop("Policy links"), gettext_noop("Links to the pages of rules that are live"),
       "shield", :list},
    "commerce-paused-note" =>
      {gettext_noop("Paused note"), gettext_noop("Says that the shop takes no orders for now"),
       "pause", :list},
    "commerce-order" =>
      {gettext_noop("Order"), gettext_noop("Where the order behind a link of an email is"),
       "receipt", :detail},
    "commerce-order-track" =>
      {gettext_noop("Parcels"),
       gettext_noop("How far each parcel is, or where and with which code to fetch it"), "truck",
       :list},
    "commerce-order-lines" =>
      {gettext_noop("What an order holds"), gettext_noop("Its products and what it comes to"),
       "list", :list},
    "commerce-order-pay" =>
      {gettext_noop("Pay an order"), gettext_noop("A button for each way to pay what is owed"),
       "coin", :detail},
    "commerce-emails-stop" =>
      {gettext_noop("Stop the emails"),
       gettext_noop("Where the link at the foot of an email leads"), "mail", :detail},
    "commerce-back-in-stock" =>
      {gettext_noop("Back in stock"), gettext_noop("Asks whether an address wants to be told"),
       "box", :detail}
  }

  @doc "What is said of a block of `MishkaCommerce.Storefront.Blocks`, nil for one that is a part of others."
  @spec said(map()) :: map() | nil
  def said(%{plugin: %{} = info}),
    do: %{
      label: info.label,
      what: info.summary,
      icon: info.icon,
      shape: :detail,
      plugin: info.label
    }

  def said(%{component: name}) do
    with {label, what, icon, shape} <- @blocks[name],
         do: %{label: words(label), what: words(what), icon: icon, shape: shape, plugin: nil}
  end

  @doc "The name of a block of the shop in words, nil for one that is only a part of others."
  @spec label(String.t()) :: String.t() | nil
  def label(name) do
    with {label, _what, _icon, _shape} <- @blocks[name], do: words(label)
  end

  defp words(text), do: Gettext.dgettext(MishkaCmsCore.Gettext, "default", text)

  @doc "What the card draws."
  @spec entry(map(), map()) :: map()
  def entry(block, _state), do: block

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div
      id={@id}
      data-testid={"commerce-block-#{@record.id}"}
      class="flex h-full flex-col overflow-hidden rounded-xl border border-[#ecebe6] bg-white"
    >
      <div aria-hidden="true" class="h-[86px] bg-[#f6f5f2] p-3">
        <.drawing shape={@record.shape} />
      </div>
      <div class="flex flex-1 flex-col gap-1 px-3 pt-[11px] pb-3">
        <div class="flex items-center gap-1.5 text-[12.5px] font-bold text-[#17161a]">
          <Components.glyph name={@record.icon} size={13} class="flex-none text-[#4f4bcc]" />
          <span class="min-w-0 flex-1">{@record.label}</span>
          <Parts.row_buttons
            :if={@table.actions?}
            table={@table}
            record={@record}
            class="flex-none justify-end [&_.lbl]:sr-only [&_button]:size-[30px] [&_button]:justify-center [&_button]:p-0 max-[640px]:[&_button]:size-11"
          />
        </div>
        <p class="m-0 text-[11px] leading-normal font-medium text-[#6f6d68]">{@record.what}</p>
        <Components.chip :if={@record.plugin} plugin icon="puzzle" class="self-start">
          {gettext("From a plugin")}
        </Components.chip>
        <p class="mt-auto mb-0 pt-1 text-[10.5px] font-bold text-[#6f6d68]">{on(@record)}</p>
      </div>
    </div>
    """
  end

  defp on(%{there: false}), do: gettext("Not in the page builder yet")
  defp on(%{pages: []}), do: gettext("On no page yet")
  defp on(%{pages: pages}), do: gettext("On: {$pages}", pages: Localized.list(Enum.uniq(pages)))

  attr(:shape, :atom, required: true)

  defp drawing(%{shape: :grid} = assigns) do
    ~H"""
    <div class="grid h-full grid-cols-4 gap-1.5">
      <span
        :for={place <- 1..4}
        class={["rounded-[5px]", (place == 2 && "bg-[#dcdaf7]") || "bg-[#e4e2dc]"]}
      ></span>
    </div>
    """
  end

  defp drawing(%{shape: :detail} = assigns) do
    ~H"""
    <div class="grid h-full grid-cols-[62px_1fr] gap-2.5">
      <span class="rounded-md bg-[#dcdaf7]"></span>
      <span class="flex flex-col gap-1.5 pt-1">
        <span class="h-[7px] w-4/5 rounded bg-[#d5d2ca]"></span>
        <span class="h-1.5 w-[55%] rounded-[3px] bg-[#e4e2dc]"></span>
        <span class="h-1.5 w-[65%] rounded-[3px] bg-[#e4e2dc]"></span>
        <span class="mt-auto h-3.5 w-[60px] rounded-[5px] bg-[#5b57d6]"></span>
      </span>
    </div>
    """
  end

  defp drawing(%{shape: :list} = assigns) do
    ~H"""
    <div class="flex h-full flex-col justify-center gap-1.5">
      <span :for={place <- 1..2} class="flex items-center gap-[7px]">
        <span class={["size-4 rounded", (place == 1 && "bg-[#dcdaf7]") || "bg-[#e4e2dc]"]}></span>
        <span class="h-1.5 flex-1 rounded-[3px] bg-[#e4e2dc]"></span>
        <span class="h-1.5 w-[26px] rounded-[3px] bg-[#d5d2ca]"></span>
      </span>
      <span class="h-[13px] rounded-[5px] bg-[#5b57d6]"></span>
    </div>
    """
  end
end
