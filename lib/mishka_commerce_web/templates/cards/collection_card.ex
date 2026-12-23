# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Cards.CollectionCard do
  @moduledoc """
  A collection of products (`MishkaCommerceWeb.Templates.Gallery`):

      %{name: "Winter mugs", other_name: "冬のマグ", pill: Design.pill(:ok, "By rule"), count: "18 products",
        note: "Everything tagged winter…", chips: ["In the menu", %{text: "1 draft", tone: :warn}], store: "Kiln & Co.",
        tiles: [%Look{}, …]}

  The first four `tiles` are drawn as a square of small pictures (`tiles/1`). They and the `count` may also be what a live
  component draws once it knows them (`MishkaCommerceWeb.Parts.Catalogue.CollectionCount`). A chip is a word, or a map with its `text` and a `tone`, or
  `plugin: true` for one a plugin brought. `dim?: true` draws a card that is not on the site quieter.
  """

  use Phoenix.Component

  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Templates.Parts

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div id={@id} class="grid grid-cols-[104px_minmax(0,1fr)] gap-3.5 p-3.5">
      <div aria-hidden="true" class={@entry[:dim?] && "opacity-50 grayscale"}>
        {pictures(@entry[:tiles])}
      </div>
      <div class="flex min-w-0 flex-col">
        <div class="flex min-w-0 items-baseline gap-2">
          <bdi class={["truncate text-[15px] font-semibold text-[#17161a]", Components.space_font()]}>
            {@entry.name}
          </bdi>
          <bdi
            :if={@entry[:other_name]}
            class="min-w-0 truncate text-[11.5px] font-medium text-[#6f6d68]"
          >
            {@entry.other_name}
          </bdi>
        </div>
        <Components.store_label :if={@entry[:store]} name={@entry.store} class="mt-0.5" />
        <div class="mt-1.5 flex flex-wrap items-center gap-1.5">
          <Components.pill :if={@entry[:pill]} entry={@entry.pill} />
          <span class="text-[11.5px] font-bold text-[#5c5a54]">{@entry[:count]}</span>
        </div>
        <p
          :if={@entry[:note]}
          class="m-0 mt-1.5 line-clamp-2 text-[11.5px] font-medium text-[#6f6d68]"
        >
          {@entry.note}
        </p>
        <div :if={@entry[:chips]} class="mt-2 flex flex-wrap gap-1.5">
          <.chip :for={chip <- @entry.chips} chip={chip} />
        </div>
        <Parts.row_buttons
          :if={@table.actions?}
          table={@table}
          record={@record}
          class="mt-2 flex-wrap"
        />
      </div>
    </div>
    """
  end

  defp pictures(tiles) when is_struct(tiles), do: tiles
  defp pictures(tiles), do: tiles(%{__changed__: nil, tiles: tiles || []})

  @doc "The square of the first four pictures, a plus for each that is missing."
  attr(:tiles, :list, required: true)

  @spec tiles(map()) :: Phoenix.LiveView.Rendered.t()
  def tiles(assigns) do
    ~H"""
    <div class="grid h-fit grid-cols-2 gap-1">
      <Components.swatch
        :for={tile <- four(@tiles)}
        look={tile}
        icon="plus"
        size={50}
      />
    </div>
    """
  end

  attr(:chip, :any, required: true)

  defp chip(%{chip: %{tone: tone, text: text}} = assigns) do
    assigns = assign(assigns, :entry, Design.pill(tone, text))

    ~H"""
    <Components.pill entry={@entry} />
    """
  end

  defp chip(%{chip: %{plugin: true}} = assigns) do
    ~H"""
    <Components.chip plugin>{@chip.text}</Components.chip>
    """
  end

  defp chip(assigns) do
    ~H"""
    <Components.chip>{@chip}</Components.chip>
    """
  end

  defp four(tiles) do
    given = Enum.take(tiles, 4)
    given ++ List.duplicate(nil, 4 - length(given))
  end
end
