# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.LanguageCard do
  @moduledoc """
  One language of the shop (`MishkaCommerce.Store.ShopLanguage` in `MishkaCommerceWeb.Templates.Gallery`): how it is read and
  where its addresses start, how much of the store is written in it, and its switch. The main one has none and is always
  shown: what is missing in another is read in it.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Templates.Parts

  @doc "The switch of a language."
  @spec switch(map()) :: map()
  def switch(%{id: id, name: name, shown: shown}),
    do: %{id: id, on: shown, label: gettext("Show the shop in {$language}", language: name)}

  defp where(%{direction: direction, prefix: prefix}) do
    [
      if(direction == "rtl", do: gettext("Right to left")),
      if(prefix,
        do: gettext("addresses start with {$prefix}", prefix: prefix),
        else: gettext("addresses without a prefix")
      )
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" · ")
  end

  defp share(%{done: done, all: all}), do: div(done * 100, all)

  defp percent(part), do: Localized.number(share(part) / 100, format: :percent)

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div class="p-3.5" data-testid={"commerce-language-#{@entry.id}"}>
      <div class="flex items-center gap-[11px]">
        <span
          aria-hidden="true"
          class={[
            "flex size-10 flex-none items-center justify-center rounded-[11px] text-xs font-bold uppercase",
            (@entry.main && "bg-[#f2f1fc] text-[#4f4bcc]") || "bg-[#f2f1ec] text-[#5c5a54]",
            Components.mono_font()
          ]}
        >
          {@entry.id}
        </span>
        <div class="min-w-0 flex-1">
          <div class="flex flex-wrap items-center gap-1.5">
            <span lang={@entry.id} class="text-sm font-bold text-[#17161a]">{@entry.name}</span>
            <Components.pill
              :if={!@entry.shown}
              entry={Design.pill(:mute, gettext("Not in the shop"))}
            />
          </div>
          <div class="mt-0.5 text-[11px] font-medium text-[#6f6d68]">{where(@entry)}</div>
        </div>
        <Components.pill :if={@entry.main} entry={Design.pill(:info, gettext("Main"))} />
        <Parts.row_buttons
          :if={@table.actions? and not @entry.main}
          table={@table}
          record={@record}
          class="flex-none justify-end"
        />
      </div>
      <div :if={@entry.parts != []} class="mt-3 flex flex-col gap-2">
        <div
          :for={part <- @entry.parts}
          class="grid grid-cols-[90px_minmax(0,1fr)_56px] items-center gap-2.5"
          data-testid={"commerce-language-#{@entry.id}-#{part.key}"}
        >
          <span class="truncate text-[11.5px] font-semibold text-[#3a382f]">{part.label}</span>
          <span
            :if={part.all == 0}
            class="col-span-2 text-end text-[11.5px] font-medium text-[#6f6d68]"
          >
            {gettext("none yet")}
          </span>
          <Components.meter
            :if={part.all > 0}
            value={share(part)}
            max={100}
            label={part.label}
            shown={gettext("{$done} of {$all}", done: part.done, all: part.all)}
            tone={if share(part) == 100, do: :ok, else: :warn}
            class="h-[7px] w-full"
          />
          <span
            :if={part.all > 0}
            class={[
              "text-end text-[11.5px] font-bold",
              (share(part) == 100 && "text-[#177a53]") || "text-[#8a5a00]"
            ]}
          >
            {percent(part)}
          </span>
        </div>
      </div>
    </div>
    """
  end
end
