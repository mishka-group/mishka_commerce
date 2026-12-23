# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Storefront.PageRow do
  @moduledoc """
  The cells of "Pages of the shop" and "Policy pages" (`MishkaCommerce.Storefront.ShopPage`,
  `MishkaCommerce.Storefront.PolicyRow`), and where the page builder opens one.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Authoring.Section
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Storefront.BlockCard

  @doc "A word of the shop or of a plugin, in the reader's language."
  @spec words(String.t()) :: String.t()
  def words(text), do: Gettext.dgettext(MishkaCmsCore.Gettext, "default", text)

  @doc "Where `actor` changes a page, nil for who may not open the page builder and for no page."
  @spec editor(String.t() | nil, map() | nil) :: String.t() | nil
  def editor(nil, _actor), do: nil

  def editor(page_id, actor),
    do: if(Section.allowed?(actor, :page), do: Section.editor_url(:page, page_id))

  @doc "An address of the site."
  @spec address(String.t() | nil) :: Phoenix.LiveView.Rendered.t()
  def address(path) do
    assigns = %{__changed__: nil, path: path}

    ~H"""
    <span
      dir="ltr"
      class={[
        "block text-start text-[11px] font-medium text-[#3a382f] [overflow-wrap:anywhere]",
        Components.mono_font()
      ]}
    >
      {@path}
    </span>
    """
  end

  @doc "The blocks of a page in words."
  @spec blocks(map()) :: [String.t()]
  def blocks(%{blocks: names}), do: names |> Enum.flat_map(&List.wrap(BlockCard.label(&1)))

  @doc "Where a page of rules is linked, in words."
  @spec links(map()) :: [String.t()]
  def links(%{links: links}), do: Enum.map(links, &link_word/1)

  defp link_word("footer"), do: gettext("Footer")
  defp link_word("checkout"), do: gettext("Checkout")
  defp link_word("emails"), do: gettext("Emails")
  defp link_word(other), do: other

  @doc "The name of a page of rules, with the plugin that brings it."
  @spec policy(map()) :: Phoenix.LiveView.Rendered.t()
  def policy(%{name: name, plugin: plugin}) do
    assigns = %{__changed__: nil, name: name, plugin: plugin}

    ~H"""
    <span class="flex min-w-0 flex-wrap items-center gap-1.5">
      <span class="text-[12.5px] font-bold text-[#17161a]">{@name}</span>
      <Components.chip :if={@plugin} icon="puzzle" plugin>{@plugin}</Components.chip>
    </span>
    """
  end

  @doc "How a page stands."
  @spec state(atom()) :: Phoenix.LiveView.Rendered.t()
  def state(state) do
    assigns = %{__changed__: nil, pill: pill(state)}

    ~H"""
    <Components.pill entry={@pill} />
    """
  end

  defp pill(:shown), do: Design.pill(:ok, gettext("Shown"))
  defp pill(:stopped), do: Design.pill(:mute, gettext("Not shown"))
  defp pill(:live), do: Design.pill(:ok, gettext("Live"))
  defp pill(:draft), do: Design.pill(:warn, gettext("Draft"))
  defp pill(:missing), do: Design.pill(:bad, gettext("Missing"))

  @doc "The switch of a page of the shop."
  @spec switch(map()) :: map()
  def switch(%{id: id, state: state, title: title}),
    do: %{id: id, on: state == :shown, label: gettext("Show {$page}", page: title)}
end
