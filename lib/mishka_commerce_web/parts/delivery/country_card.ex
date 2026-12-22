# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.CountryCard do
  @moduledoc """
  One country on the page of a zone, ticked when it is in it (`MishkaCommerce.Delivery.CountryRow` in
  `MishkaCommerceWeb.Templates.Gallery`). The whole card is the button that takes it in or lets it go.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.FieldTypes.Countries

  @spec entry(map(), map()) :: map()
  def entry(%{name: name, inside: inside} = country, _state),
    do: %{name: name, inside?: inside, note: note(country)}

  defp note(%{inside: true, home: true}), do: gettext("Home country")
  defp note(%{inside: true}), do: gettext("In this zone")
  defp note(%{zone_name: nil}), do: gettext("In no zone")
  defp note(%{zone_name: zone}), do: gettext("In {$zone}", zone: zone)

  @doc "What a press on the card does, for a screen reader."
  @spec label(map()) :: String.t()
  def label(%{inside: true, name: name}),
    do: gettext("{$country} is in this zone. Take it out", country: name)

  def label(%{zone_name: nil, name: name}),
    do: gettext("{$country} is in no zone. Add it to this one", country: name)

  def label(%{zone_name: zone, name: name}),
    do: gettext("{$country} is in {$zone}. Move it to this zone", country: name, zone: zone)

  @doc "What a press tells the page: the country, and whether it is to be in the zone."
  @spec press(map()) :: map()
  def press(%{id: code, inside: inside}), do: %{id: code, in: not inside}

  @doc "The parts of the world to look in."
  @spec regions() :: [{String.t(), String.t()}]
  def regions,
    do:
      for(
        %{value: value, label: label} <- Countries.regions(),
        value != "all",
        do: {label, value}
      )

  @spec more() :: String.t()
  def more, do: gettext("Show more countries")

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div
      id={@id}
      class={[
        "mk-row flex h-full items-center gap-[9px] rounded-[10px] border px-2.5 py-2 max-[640px]:min-h-11",
        (@entry.inside? && "border-[#cfccf5] bg-[#f7f6ff]") || "border-[#ecebe6] bg-white"
      ]}
    >
      <span
        aria-hidden="true"
        class={[
          "grid size-[18px] flex-none place-items-center rounded-md border-[1.5px] text-white",
          (@entry.inside? && "border-[#5b57d6] bg-[#5b57d6]") || "border-[#cfccc4] bg-white"
        ]}
      >
        <Components.glyph :if={@entry.inside?} name="check" size={11} stroke="3" />
      </span>
      <span class="min-w-0 flex-1">
        <span class="block truncate text-xs font-bold text-[#17161a]">{@entry.name}</span>
        <span class="block truncate text-[10.5px] font-medium text-[#6f6d68]">{@entry.note}</span>
      </span>
    </div>
    """
  end
end
