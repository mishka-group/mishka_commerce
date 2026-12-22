# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.ThumbBar do
  @moduledoc """
  The bar for the thumb at the foot of every Commerce page on a phone: Overview, Orders with the
  number that waits, Products, Customers, and More, which opens the sheet of every Commerce page the
  reader may open. That sheet is the core's (`#admin-section-sheet`), the one the section's name opens
  in the phone's top bar, so there is one list of pages.

  A tab is drawn when `MishkaCommerceWeb.SidebarMenu` has its entry and the reader sees it, so a page
  that is not built yet has no tab. The page being read marks its tab through its entry's parents; any
  other page, and one whose tab the reader does not see, marks More. The number is the sidebar's (`@sidebar_counts`, kept live by the core).
  `MishkaCommerceWeb.Components.design_styles/1` draws the bar and keeps the page's end clear of it.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Sidebar
  alias MishkaCmsCore.Sidebar.Counts
  alias MishkaCommerceWeb.{Components, SidebarMenu}
  alias Phoenix.LiveView.JS

  @tabs [
    {"commerce.overview", "home"},
    {"commerce.orders", "receipt"},
    {"commerce.products", "box"},
    {"commerce.customers", "users"}
  ]
  @keys Enum.map(@tabs, &elem(&1, 0))
  @sheet "admin-section-sheet"

  @doc "The bar for `user` on the page `page` (its LiveView module)."
  attr(:page, :atom, default: nil)
  attr(:user, :any, required: true)
  attr(:counts, :map, default: nil, doc: "the page's `@sidebar_counts`, kept live by the core")

  @spec thumb_bar(map()) :: Phoenix.LiveView.Rendered.t()
  def thumb_bar(assigns) do
    user = AccessPermissions.with_permissions(assigns.user)
    tabs = tabs(user)

    assigns =
      assign(assigns,
        here: assigns.page |> tab() |> among(tabs),
        tabs: tabs,
        counts: assigns.counts || Counts.for_viewer(Map.get(user, :site_id)),
        sheet: @sheet
      )

    ~H"""
    <nav
      aria-label={gettext("Commerce")}
      class="fixed inset-x-0 bottom-0 z-[45] hidden min-h-[66px] border-t border-[#ecebe6] bg-white px-2 pt-[7px] pb-[max(10px,env(safe-area-inset-bottom))] max-[640px]:flex"
      data-testid="commerce-thumb-bar"
    >
      <.link
        :for={{item, icon} <- @tabs}
        navigate={item.path}
        aria-current={@here == item.key && "page"}
        class={[tab_class(@here == item.key), "no-underline"]}
        data-testid={"commerce-thumb-#{String.replace_prefix(item.key, "commerce.", "")}"}
      >
        <Components.glyph name={icon} size={19} />
        {Gettext.dgettext(MishkaCmsCore.Gettext, "default", item.label)}
        <span
          :if={waiting(@counts, item.key) > 0}
          class="absolute top-0.5 left-[calc(50%+6px)] flex h-4 min-w-4 items-center justify-center rounded-lg bg-[#5b57d6] px-1 text-[9.5px] font-extrabold text-white"
          data-testid="commerce-thumb-count"
        >
          {waiting(@counts, item.key)}
        </span>
      </.link>
      <button
        type="button"
        phx-click={JS.show(to: "##{@sheet}")}
        aria-haspopup="dialog"
        aria-controls={@sheet}
        class={[tab_class(@here == :more), "cursor-pointer border-0"]}
        data-testid="commerce-thumb-more"
      >
        <Components.glyph name="grid" size={19} />
        {gettext("More")}
      </button>
    </nav>
    """
  end

  @tab "relative flex h-[49px] flex-1 flex-col items-center justify-center gap-[3px] rounded-xl text-[10.5px] font-bold"

  defp tab_class(true), do: @tab <> " bg-[#f2f1fc] text-[#4f4bcc]"
  defp tab_class(false), do: @tab <> " bg-transparent text-[#6f6d68]"

  defp tabs(user) do
    seen =
      for item <- SidebarMenu.items(), Sidebar.visible_to?(item, user), into: %{} do
        {item.key, item}
      end

    for {key, icon} <- @tabs, item = seen[key], do: {item, icon}
  end

  defp among(key, tabs) do
    case Enum.any?(tabs, fn {item, _icon} -> item.key == key end) do
      true -> key
      false -> :more
    end
  end

  @doc "The tab the page `page` (a LiveView module) marks: an entry's key, or `:more`."
  @spec tab(module() | nil) :: String.t() | :more
  def tab(page) do
    items = SidebarMenu.items()

    items
    |> Enum.filter(&(&1.module == page and &1.key != "commerce"))
    |> Enum.find_value(:more, &climb(&1.key, items))
  end

  defp climb(key, _items) when key in @keys, do: key

  defp climb(key, items) do
    case Enum.find(items, &(&1.key == key)) do
      %{mark: mark} when is_binary(mark) -> climb(mark, items)
      %{parent: parent} when is_binary(parent) -> climb(parent, items)
      _top -> nil
    end
  end

  # A plain number says how many there are, and only a toned one that something waits.
  defp waiting(counts, key) do
    case counts do
      %{^key => {_count, :plain}} -> 0
      %{^key => {count, _tone}} when is_integer(count) -> count
      _none -> 0
    end
  end
end
