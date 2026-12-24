# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Today do
  @moduledoc """
  The dark band "Today, live": the sales of today against the same hours a week ago, the orders of every hour as bars with those of
  that day behind them, the numbers a person looks at all day, and how much of the goal of the month there is.

  A day and an hour are the store's, by its own clock. Every number opens the list it counts.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.{Localized, Settings}
  alias MishkaCommerce.{Numbers, Permissions}
  alias MishkaCommerce.Numbers.Cards
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.OrderWords
  alias MishkaCommerceWeb.Parts.Overview.Frame
  alias MishkaCommerceWeb.Shared.FormWindow

  @window "commerce-overview-goal"
  @orders "/admin/dashboard/commerce/orders"
  @turn 2 * 3.14159 * 34

  @doc "The window that sets the goal of the month."
  @spec window() :: String.t()
  def window, do: @window

  @doc false
  @spec load(map(), map(), map()) :: map() | :failed
  def load(user, _config, _context), do: Frame.read(__MODULE__, :gathered, [user])

  @doc "What the band shows, read as `user`."
  @spec gathered(map()) :: map()
  def gathered(user) do
    hours = Numbers.hours(user)
    [first | _others] = totals = Numbers.today(user)
    main = Enum.find(totals, first, &(&1.currency == hours.currency))

    %{
      hours: hours,
      sales: main.sales,
      others: totals |> List.delete(main) |> Enum.map(& &1.sales) |> Enum.reject(&Money.zero?/1),
      placed: Enum.sum_by(totals, & &1.placed),
      units: Enum.sum_by(totals, & &1.units),
      average: Numbers.average(main),
      refunds: Numbers.amounts(totals, :refunds),
      stages: Cards.stages(user),
      seen: if(sees_visits?(user), do: Cards.seen(user)),
      goal: Numbers.goal(user)
    }
  end

  defp sees_visits?(user),
    do: Settings.permitted?(%{permission: Permissions.names(:storefront)}, user)

  @doc "Draws the band."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(%{data: :failed} = assigns) do
    ~H"""
    <div class={[Components.surface(), "p-5"]} data-testid={Frame.testid(@widget)}>
      <Frame.failed widget={@widget} />
    </div>
    """
  end

  def render(assigns) do
    assigns =
      assign(assigns,
        may_set?: may_set?(assigns.current_user),
        one_store?: assigns.current_user.site_id != nil
      )

    ~H"""
    <section
      class={[
        "grid grid-cols-[1.25fr_1fr] overflow-hidden rounded-[18px] text-white max-[1180px]:grid-cols-1",
        Components.dark_block()
      ]}
      aria-label={Settings.text(@widget.title)}
      data-testid={Frame.testid(@widget)}
    >
      <div class="min-w-0 p-6 max-[640px]:p-5">
        <div class="flex flex-wrap items-center gap-2 text-[11px] font-bold tracking-[0.08em] text-[#c9c7c2] uppercase">
          <span aria-hidden="true" class="mk-pulse size-2 rounded-full bg-[#1f9d6b]"></span>
          {gettext("Today, live")}
        </div>
        <div class="mt-2 flex flex-wrap items-baseline gap-x-3 gap-y-1">
          <.link
            navigate={orders("period=today")}
            class={[
              "block text-[38px] leading-tight font-semibold tracking-[-0.02em] text-white no-underline hover:underline max-[640px]:text-[30px]",
              Components.space_font()
            ]}
            data-testid="commerce-overview-today-sales"
          >
            {Frame.shown(@data.sales)}
          </.link>
          <Frame.change now={@data.sales} before={@data.hours.week_ago} dark />
          <span class="text-[12px] font-medium text-[#c9c7c2]">
            {gettext("{$amount} by this hour a week ago", amount: Frame.shown(@data.hours.week_ago))}
          </span>
        </div>
        <div :for={sales <- @data.others} class="text-[14px] font-semibold text-[#d9d7d2]">
          {Frame.shown(sales)}
        </div>
        <.bars hours={@data.hours} />
      </div>
      <div class="flex min-w-0 flex-col border-s border-[#2f2d35] max-[1180px]:border-s-0 max-[1180px]:border-t">
        <ul class="m-0 grid flex-1 list-none grid-cols-3 gap-px bg-[#2f2d35] p-0 max-[640px]:grid-cols-2">
          <.vital
            key="orders"
            label={gettext("Orders today")}
            value={@data.placed}
            to={orders("period=today")}
          />
          <.vital key="units" label={gettext("Units sold")} value={@data.units} />
          <.vital key="average" label={gettext("Average order")} value={@data.average} />
          <.vital
            key="to-ship"
            label={gettext("To ship")}
            value={@data.stages.to_ship}
            note={late(@data.stages.oldest)}
            to={orders("lane=to_ship")}
          />
          <.vital
            key="on-hold"
            label={gettext("On hold")}
            value={@data.stages.on_hold}
            to={orders("lane=on_hold")}
          />
          <.vital key="refunds" label={gettext("Given back")} value={hd(@data.refunds)} />
          <.vital
            :if={@data.seen}
            key="seen"
            label={gettext("Pages seen")}
            value={@data.seen}
            note={gettext("in 30 days")}
            wide
          />
        </ul>
        <.goal goal={@data.goal} may_set?={@may_set?} one_store?={@one_store?} />
      </div>
    </section>
    """
  end

  defp may_set?(%{site_id: nil}), do: false

  defp may_set?(user),
    do: Settings.permitted?(%{permission: Permissions.names(:settings)}, user)

  defp orders(filter), do: @orders <> "?orders_filter_" <> filter

  defp late(nil), do: nil
  defp late(at), do: gettext("the oldest {$ago}", ago: Localized.ago(at))

  attr(:hours, :map, required: true)

  defp bars(%{hours: hours} = assigns) do
    top = Enum.max([1 | Enum.map(hours.now ++ hours.before, & &1.placed)])

    assigns =
      assign(assigns,
        top: top,
        pairs: Enum.zip(hours.now, hours.before),
        came: Enum.filter(hours.now, &(&1.placed > 0))
      )

    ~H"""
    <figure
      class="m-0 mt-5 min-w-0"
      data-testid="commerce-overview-today-hours"
    >
      <figcaption class="mb-2 flex flex-wrap items-center gap-x-4 gap-y-1 text-[11px] font-medium text-[#c9c7c2]">
        <span class="inline-flex items-center gap-1.5">
          <span aria-hidden="true" class="size-2 rounded-[2px] bg-[#2aa877]"></span>{gettext(
            "Orders each hour"
          )}
        </span>
        <span class="inline-flex items-center gap-1.5">
          <span aria-hidden="true" class="size-2 rounded-[2px] bg-[#45434b]"></span>{gettext(
            "The same day a week ago"
          )}
        </span>
      </figcaption>
      <ul class="sr-only">
        <li :for={hour <- @came}>{said(hour)}</li>
        <li :if={@came == []}>{gettext("No order came yet today.")}</li>
      </ul>
      <div aria-hidden="true" class="flex h-[96px] items-end gap-[3px] max-[640px]:gap-0.5">
        <span
          :for={{now, before} <- @pairs}
          title={said(now)}
          class="relative flex h-full flex-1 items-end"
        >
          <span
            class="absolute inset-x-0 bottom-0 rounded-t-[3px] bg-[#45434b]"
            style={"height: #{Frame.share(before.placed, @top)}%"}
          ></span>
          <span
            class={[
              "relative w-full rounded-t-[3px]",
              (now.clock == @hours.clock && "mk-blink bg-[#b5b2ff]") || "bg-[#2aa877]",
              now.clock <= @hours.clock && "min-h-[2px]"
            ]}
            style={"height: #{Frame.share(now.placed, @top)}%"}
          ></span>
        </span>
      </div>
      <div
        aria-hidden="true"
        class={["mt-1.5 flex justify-between text-[10px] text-[#a8a5a0]", Components.mono_font()]}
      >
        <span :for={clock <- [0, 6, 12, 18, 23]}>{clock(clock)}</span>
      </div>
    </figure>
    """
  end

  defp said(hour) do
    gettext("{$hour}: {$orders}, {$sales}",
      hour: clock(hour.clock),
      orders: OrderWords.orders(hour.placed),
      sales: Frame.shown(hour.sales)
    )
  end

  @doc "An hour of the clock as the reader writes it."
  @spec clock(0..23) :: String.t()
  def clock(hour), do: Localized.time(Time.new!(hour, 0, 0))

  attr(:goal, :map, default: nil)
  attr(:may_set?, :boolean, required: true)
  attr(:one_store?, :boolean, required: true)

  defp goal(assigns) do
    assigns = assign(assigns, :turn, @turn)

    ~H"""
    <div
      :if={@goal}
      class="flex items-center gap-4 border-t border-[#2f2d35] px-5 py-4"
      data-testid="commerce-overview-goal"
    >
      <span
        role="meter"
        aria-label={gettext("Goal for {$month}", month: month(@goal))}
        aria-valuemin="0"
        aria-valuemax="100"
        aria-valuenow={min(@goal.share, 100)}
        aria-valuetext={Frame.percent(@goal.share)}
        class="relative grid size-[64px] flex-none place-items-center"
      >
        <svg viewBox="0 0 84 84" aria-hidden="true" class="absolute inset-0 -rotate-90">
          <circle cx="42" cy="42" r="34" fill="none" stroke="#38363e" stroke-width="8" />
          <circle
            cx="42"
            cy="42"
            r="34"
            fill="none"
            stroke="#8b87f0"
            stroke-width="8"
            stroke-linecap="round"
            stroke-dasharray={@turn}
            stroke-dashoffset={@turn * (1 - min(max(@goal.share, 0), 100) / 100)}
          />
        </svg>
        <span class={["text-[13px] font-semibold", Components.space_font()]}>
          {Frame.percent(@goal.share)}
        </span>
      </span>
      <div class="min-w-0 text-[12px] font-medium text-[#c9c7c2]">
        <div class="text-[13px] font-bold text-white">
          {gettext("Goal for {$month}", month: month(@goal))}
        </div>
        <div>
          {gettext("{$sales} of {$goal}",
            sales: Frame.shown(@goal.sales),
            goal: Frame.shown(@goal.goal)
          )}
        </div>
        <div>{pace(@goal)}</div>
        <.set :if={@may_set?} label={gettext("Change the goal")} />
      </div>
    </div>
    <div
      :if={!@goal and @one_store? and @may_set?}
      class="border-t border-[#2f2d35] px-5 py-4 text-[12px] font-medium text-[#c9c7c2]"
      data-testid="commerce-overview-goal"
    >
      <div class="text-[13px] font-bold text-white">{gettext("No goal for the month")}</div>
      {gettext("Say what the store wants to sell, and see each day how far it is.")}
      <.set label={gettext("Set a goal")} />
    </div>
    """
  end

  attr(:label, :string, required: true)

  defp set(assigns) do
    assigns = assign(assigns, :window, @window)

    ~H"""
    <button
      type="button"
      phx-click={FormWindow.open(@window)}
      aria-haspopup="dialog"
      class="mt-1.5 block cursor-pointer border-0 bg-transparent p-0 text-[12px] font-bold text-[#b5b2ff] hover:underline max-[640px]:min-h-11"
      data-testid="commerce-overview-goal-set"
    >
      {@label}
    </button>
    """
  end

  defp month(%{month: day}), do: Localized.date(day, :yMMMM)

  defp pace(%{pace: pace, paced: paced}) when paced >= 100,
    do: gettext("At this pace {$amount}, above the goal", amount: Frame.shown(pace))

  defp pace(%{pace: pace, paced: paced}) do
    gettext("At this pace {$amount}, {$percent} of it",
      amount: Frame.shown(pace),
      percent: Frame.percent(paced)
    )
  end

  attr(:key, :string, required: true)
  attr(:label, :string, required: true)
  attr(:value, :any, required: true)
  attr(:note, :string, default: nil)
  attr(:to, :string, default: nil)
  attr(:wide, :boolean, default: false)

  defp vital(assigns) do
    ~H"""
    <li
      class={["relative min-w-0 bg-[#17161a] px-5 py-4", @wide && "col-span-full"]}
      data-testid={"commerce-overview-today-#{@key}"}
    >
      <div class="text-[10.5px] font-bold text-[#c9c7c2]">
        <.link
          :if={@to}
          navigate={@to}
          class="text-inherit no-underline after:absolute after:inset-0 after:content-[''] hover:underline"
        >
          {@label}
        </.link>
        <span :if={!@to}>{@label}</span>
      </div>
      <div class={[
        "mt-0.5 text-lg font-semibold text-white [overflow-wrap:anywhere]",
        Components.space_font()
      ]}>
        <span class="mk-tick" id={"vital-#{@key}-#{:erlang.phash2(@value)}"}>{Frame.shown(@value)}</span>
      </div>
      <div :if={@note} class="text-[11px] font-medium text-[#a8a5a0]">{@note}</div>
    </li>
    """
  end
end
