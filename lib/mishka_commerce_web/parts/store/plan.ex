# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.Plan do
  @moduledoc """
  The dark card of the Settings page on an install of one's own: what the shop runs on and what it costs. An install of
  Mishka Cloud has the card of its plan in this place (`MishkaCommerce.Limits.cloud?/0`).
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Components

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    assigns = assign(assigns, :rows, rows())

    ~H"""
    <section
      class={["rounded-2xl p-5 text-white", Components.dark_block()]}
      data-testid="commerce-settings-plan"
    >
      <div class="flex items-center justify-between gap-2.5">
        <h2 class="m-0 text-[10.5px] font-bold text-white/65">{gettext("Self-hosted")}</h2>
        <span class="rounded-full bg-white/15 px-2.5 py-1 text-[11px] font-bold text-white">
          {gettext("Open source")}
        </span>
      </div>
      <div class={["mt-2 text-[26px] leading-tight text-white", Components.serif_font()]}>
        {gettext("Your own server")}
      </div>
      <p class="mt-1 mb-0 text-xs leading-normal text-white/75">
        {gettext(
          "Commerce runs inside your Mishka CMS. Nothing is paid to Mishka for a sale, and updates come with the CMS."
        )}
      </p>
      <dl class="mt-3.5 mb-0">
        <div
          :for={{label, value} <- @rows}
          class="flex justify-between gap-3 border-t border-white/10 py-2 text-xs"
        >
          <dt class="text-white/70">{label}</dt>
          <dd class="m-0 text-end font-bold text-white">{value}</dd>
        </div>
      </dl>
    </section>
    """
  end

  defp rows do
    [
      {gettext("Commerce"), gettext("Version {$version}", version: version())},
      {gettext("Updates"), gettext("With the CMS")},
      {gettext("Fee on payments"), gettext("None, only the provider's")}
    ]
  end

  defp version, do: :mishka_commerce |> Application.spec(:vsn) |> to_string()
end
