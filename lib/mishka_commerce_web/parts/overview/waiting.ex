# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Waiting do
  @moduledoc """
  "Needs you": what waits for the person, the same list as the bell of the top bar (`MishkaCommerce.Numbers.Needs`). Four lines
  show and a button opens the rest. Each leads to the page that settles it.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Numbers.Needs
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Overview.Frame
  alias Phoenix.LiveView.JS

  @shown 4

  @doc false
  @spec load(map(), map(), map()) :: [struct()] | :failed
  def load(user, _config, _context), do: Frame.read(Needs, :of, [user])

  @doc "Draws the lines, or that nothing waits."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    lines = if is_list(assigns.data), do: assigns.data, else: []
    {first, rest} = Enum.split(lines, @shown)
    assigns = assign(assigns, first: first, rest: rest, pill: pill(Needs.count(lines)))

    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="bell"
      tone={if(@first == [], do: :ok, else: :warn)}
      sub={@first != [] && gettext("A buyer or money waits on each of these.")}
      pill={@pill}
    >
      <div :if={@first == []} class="flex items-center gap-3 rounded-xl bg-[#faf9f7] px-4 py-3.5">
        <Components.tile icon="check" tone={:ok} />
        <div class="min-w-0">
          <div class="text-[13px] font-bold text-[#17161a]">{gettext("Nothing waits on you")}</div>
          <div class="mt-0.5 text-[12px] font-medium text-[#6f6d68]">
            {gettext("Orders are shipped, stock is fine and no buyer asks for anything.")}
          </div>
        </div>
      </div>
      <ul :if={@first != []} class="m-0 flex list-none flex-col gap-2 p-0">
        <.line :for={need <- @first} need={need} />
      </ul>
      <ul
        :if={@rest != []}
        id="commerce-overview-needs-rest"
        class="m-0 mt-2 hidden list-none flex-col gap-2 p-0"
      >
        <.line :for={need <- @rest} need={need} />
      </ul>
      <button
        :if={@rest != []}
        type="button"
        id="commerce-overview-needs-read-more"
        phx-click={
          JS.show(to: "#commerce-overview-needs-rest", display: "flex")
          |> JS.focus_first(to: "#commerce-overview-needs-rest")
          |> JS.hide()
        }
        class="mk-b2 mt-2 flex h-9 w-full cursor-pointer items-center justify-center rounded-[10px] border border-[#ecebe6] bg-white text-xs font-bold text-[#4f4bcc] max-[640px]:h-11"
      >
        {gettext("Read more: {$count} more wait", count: length(@rest))}
      </button>
    </Frame.card>
    """
  end

  defp pill(0), do: Design.pill(:ok, gettext("all clear"))
  defp pill(count), do: Design.pill(:warn, gettext("{$count} open", count: count))

  attr(:need, :map, required: true)

  defp line(assigns) do
    ~H"""
    <li class="@container">
      <.link
        navigate={@need.link}
        class={[
          "mk-card flex items-center gap-3 rounded-xl border px-3 py-2.5 text-inherit no-underline",
          Design.tone(@need.tone).border
        ]}
        data-testid={"commerce-overview-needs-#{@need.id}"}
      >
        <span class="hidden flex-none @[240px]:block">
          <Components.tile icon={@need.icon} tone={@need.tone} size={32} />
        </span>
        <span class="min-w-0 flex-1">
          <span class="block text-[12.5px] font-bold text-[#17161a]">{@need.title}</span>
          <span
            :if={@need.detail}
            class="block text-[11.5px] font-medium text-[#6f6d68] [overflow-wrap:anywhere]"
          >
            <bdi>{@need.detail}</bdi>
          </span>
        </span>
        <span
          :if={@need.count > 1}
          class={[
            "flex h-6 min-w-6 flex-none items-center justify-center rounded-full px-1.5 text-[11px] font-extrabold",
            Design.tone(@need.tone).bg,
            Design.tone(@need.tone).fg
          ]}
        >
          {Localized.number(@need.count)}
        </span>
        <Components.glyph name="chevr" size={14} class="text-[#a8a5a0] rtl:-scale-x-100" />
      </.link>
    </li>
    """
  end
end
