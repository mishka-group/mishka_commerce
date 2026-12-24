# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Stages do
  @moduledoc ~S("From paid to delivered": how many orders wait at each stage, each a link to its tab of the orders list.)

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Numbers.Cards
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Overview.Frame

  @doc false
  @spec load(map(), map(), map()) :: map() | :failed
  def load(user, _config, _context), do: Frame.read(Cards, :stages, [user])

  @doc "Draws the four stages, and how many orders stand still."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="truck"
      tone={:blue}
      sub={sub(@data)}
      pill={held(@data)}
    >
      <ol class="m-0 grid list-none grid-cols-4 gap-2.5 p-0 max-[640px]:grid-cols-2">
        <li :for={{key, label, icon, tone, note} <- stages()} class="relative min-w-0">
          <.link
            navigate={"/admin/dashboard/commerce/orders?orders_filter_lane=#{key}"}
            class={[
              "mk-card block h-full rounded-xl border px-3.5 py-3 text-inherit no-underline",
              Design.tone(tone).border,
              Design.tone(tone).bg
            ]}
            data-testid={"commerce-overview-stages-#{key}"}
          >
            <span class={["flex items-center gap-1.5 text-[11px] font-bold", Design.tone(tone).fg]}>
              <Components.glyph name={icon} size={13} /> {label}
            </span>
            <span class={["mt-1 block text-2xl font-semibold text-[#17161a]", Components.space_font()]}>
              {Localized.number(@data[key])}
            </span>
            <span class="block text-[11px] font-medium text-[#6f6d68]">{note}</span>
          </.link>
        </li>
      </ol>
    </Frame.card>
    """
  end

  defp stages do
    [
      {:to_ship, gettext("To ship"), "box", :warn, gettext("paid, not packed")},
      {:packed, gettext("Packed"), "gift", :info, gettext("waits to leave")},
      {:on_its_way, gettext("On its way"), "truck", :blue, gettext("with the courier")},
      {:delivered, gettext("Delivered"), "check", :ok, gettext("in 30 days")}
    ]
  end

  defp sub(%{oldest: %DateTime{} = at}),
    do: gettext("The one that waits longest was paid {$ago}.", ago: Localized.ago(at))

  defp sub(_none), do: gettext("No paid order waits to be packed.")

  defp held(%{on_hold: held}) when held > 0,
    do: Design.pill(:bad, gettext("{$count} on hold", count: held))

  defp held(_none), do: nil
end
