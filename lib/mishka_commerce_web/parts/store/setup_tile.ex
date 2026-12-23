# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.SetupTile do
  @moduledoc """
  One tile of "Set up elsewhere" on the Settings page: a part of the store that has a page of its own, and where it
  stands. A part of `commerce:settings:sections` with `area: "setup"` draws one:

      use MishkaCommerce.Slot,
        place: MishkaCommerce.Events.settings_sections(),
        key: "pay_tile", label: gettext_noop("Payments"), summary: ..., order: 20, area: "setup",
        render: {MyArea.Tile, :payments},
        permissions: ["admin:dashboard:commerce:payment"]

      def payments(assigns) do
        assigns = assign(assigns, :ways, ways(assigns.context.site_id))

        ~H\"\"\"
        <SetupTile.tile title={gettext("Payments")} sub={@ways} icon="card"
          path="/admin/dashboard/commerce/payments" state={Design.pill(:ok, gettext("Ready"))} />
        \"\"\"
      end

  The permissions are those of the page it opens, so nobody is shown a page that is closed to them.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerce.Store.Helpers.{Rates, ShopLanguages}
  alias MishkaCommerceWeb.{Components, Design}

  attr(:title, :string, required: true)
  attr(:sub, :string, required: true)
  attr(:icon, :string, required: true)
  attr(:path, :string, required: true)
  attr(:state, :map, required: true, doc: "a pill (`MishkaCommerceWeb.Design.pill/2`)")
  attr(:testid, :string, default: nil)

  @spec tile(map()) :: Phoenix.LiveView.Rendered.t()
  def tile(assigns) do
    ~H"""
    <.link
      navigate={@path}
      class="mk-card flex items-center gap-[11px] rounded-xl border border-[#ecebe6] bg-white px-[13px] py-[11px] text-inherit no-underline"
      data-testid={@testid}
    >
      <Components.tile icon={@icon} tone={:mute} size={34} />
      <span class="min-w-0 flex-1">
        <span class="block text-[12.5px] font-bold text-[#17161a]">{@title}</span>
        <span class="block text-[11px] font-medium [overflow-wrap:anywhere] text-[#6f6d68]">
          {@sub}
        </span>
      </span>
      <Components.pill entry={@state} />
    </.link>
    """
  end

  @doc "Where the languages and the currencies stand."
  @spec languages(map()) :: Phoenix.LiveView.Rendered.t()
  def languages(%{context: %{site_id: site_id}} = assigns) do
    languages =
      site_id |> ShopLanguages.shown() |> Enum.map(&Languages.name/1) |> Localized.list()

    assigns = assign(assigns, sub: said(languages, Rates.of(site_id)))

    ~H"""
    <.tile
      title={gettext("Languages")}
      sub={@sub}
      icon="lang"
      path="/admin/dashboard/commerce/languages"
      state={Design.pill(:ok, gettext("Ready"))}
      testid="commerce-settings-tile-languages"
    />
    """
  end

  defp said(languages, nil), do: languages

  defp said(languages, %{base: base} = rates),
    do: Bidi.dotted([languages, Localized.list([base | Rates.codes(rates)])])
end
