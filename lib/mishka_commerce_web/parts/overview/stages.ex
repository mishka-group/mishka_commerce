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
      <div class="@container">
        <ol class="m-0 grid list-none grid-cols-2 gap-2 p-0 @[600px]:grid-cols-4 @[600px]:gap-0">
          <li :for={{key, label, icon, tone, note} <- stages()} class="min-w-0">
            <.link
              navigate={"/admin/dashboard/commerce/orders?orders_filter_lane=#{key}"}
              class={[
                "block h-full rounded-xl px-3.5 py-3.5 no-underline hover:brightness-[0.97] @[600px]:rounded-none @[600px]:ps-6 @[600px]:pe-5",
                "@[600px]:[clip-path:polygon(0_0,calc(100%-14px)_0,100%_50%,calc(100%-14px)_100%,0_100%,14px_50%)] @[600px]:rtl:[clip-path:polygon(14px_0,100%_0,calc(100%-14px)_50%,100%_100%,14px_100%,0_50%)]",
                Design.tone(tone).bg,
                Design.tone(tone).fg
              ]}
              data-testid={"commerce-overview-stages-#{key}"}
            >
              <span class="flex items-center gap-1.5 text-[11px] font-bold">
                <Components.glyph name={icon} size={13} /> {label}
              </span>
              <span class={["mt-1 block text-2xl font-semibold", Components.space_font()]}>
                {Localized.number(@data[key])}
              </span>
              <span class="block text-[11px] font-semibold">{note}</span>
              <span aria-hidden="true" class="mt-2 block h-1 overflow-hidden rounded-full bg-black/10">
                <span
                  class="block h-full rounded-full bg-current"
                  style={"width: #{Frame.share(@data[key], top(@data))}%"}
                ></span>
              </span>
            </.link>
          </li>
        </ol>
      </div>
    </Frame.card>
    """
  end

  defp top(data), do: Enum.max([1 | Enum.map(stages(), &data[elem(&1, 0)])])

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
