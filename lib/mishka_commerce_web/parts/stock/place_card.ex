# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Stock.PlaceCard do
  @moduledoc """
  One place of a store (`MishkaCommerce.Stock.Fragments.PlaceTable` in `MishkaCommerceWeb.Templates.Gallery`): what it
  is called and how much is in it. A press opens it.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Stock.Words
  alias MishkaCommerceWeb.Shared.StoreName

  @doc "What the card draws."
  @spec entry(map(), map()) :: map()
  def entry(place, %{current_user: user}) do
    %{
      name: place.name,
      store: if(is_nil(user.site_id), do: StoreName.of(place.site_id)),
      note: gettext("in {$variants}", variants: Words.variants(place.variant_count)),
      units: Words.units(place.units)
    }
  end

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div class="mk-row flex h-full items-center gap-2.5 rounded-lg px-2 py-1.5 max-[640px]:min-h-11">
      <span class="min-w-0 flex-1">
        <span class="block truncate text-xs font-bold text-[#17161a]"><bdi>{@entry.name}</bdi></span>
        <span class="block truncate text-[10.5px] font-medium text-[#6f6d68]">
          {@entry.store || @entry.note}
        </span>
      </span>
      <span class="text-xs font-bold whitespace-nowrap text-[#17161a]">{@entry.units}</span>
    </div>
    """
  end

  @doc "The button that reads the next places."
  @spec more() :: String.t()
  def more, do: gettext("Show more places")
end
