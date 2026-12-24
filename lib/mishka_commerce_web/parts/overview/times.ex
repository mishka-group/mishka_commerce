# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Times do
  @moduledoc """
  "When buyers order": the orders of the last four weeks by the day of the week and the hour of the store's clock. The darker an
  hour, the more came in it. For who does not see the colours each day says its number and its best hour in words.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Numbers
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.OrderWords
  alias MishkaCommerceWeb.Parts.Overview.{Frame, Today}

  @monday ~D[2024-01-01]

  @doc false
  @spec load(map(), map(), map()) :: map() | :failed
  def load(user, _config, _context), do: Frame.read(Numbers, :week, [user])

  @doc "Draws the week."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    week = if is_map(assigns.data), do: assigns.data, else: %{}
    busiest = Enum.max_by(week, &elem(&1, 1), fn -> nil end)

    assigns =
      assign(assigns,
        week: week,
        busiest: busiest,
        top: if(busiest, do: elem(busiest, 1), else: 1),
        all: week |> Map.values() |> Enum.sum()
      )

    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="clock"
      sub={gettext("The last four weeks, by the clock of the store.")}
      empty={if(@week == %{}, do: gettext("No order came in these weeks."))}
    >
      <figure class="m-0 min-w-0" data-testid="commerce-overview-times-week">
        <figcaption class="sr-only">{said(@busiest)}</figcaption>
        <ul class="sr-only">
          <li :for={day <- 1..7}>{day_said(@week, day)}</li>
        </ul>
        <div
          aria-hidden="true"
          class="grid grid-cols-[34px_repeat(24,minmax(0,1fr))_38px] items-center gap-[2px]"
        >
          <%= for day <- 1..7 do %>
            <span class="text-[10.5px] font-bold text-[#6f6d68]">{day(day, :E)}</span>
            <span
              :for={clock <- 0..23}
              title={hour_said(day, clock, Map.get(@week, {day, clock}, 0))}
              class={[
                "h-[18px] rounded-[3px]",
                shade(Map.get(@week, {day, clock}, 0), @top),
                @busiest && elem(@busiest, 0) == {day, clock} && "outline-2 outline-[#17161a]"
              ]}
            ></span>
            <span class="text-end text-[10.5px] font-semibold text-[#6f6d68]">
              {@week |> of_day(day) |> Numbers.percent(@all) |> Frame.percent()}
            </span>
          <% end %>
          <span></span>
          <span
            :for={clock <- [0, 6, 12, 18]}
            class={["col-span-6 text-[10px] text-[#6f6d68]", Components.mono_font()]}
          >
            {Today.clock(clock)}
          </span>
        </div>
        <div
          aria-hidden="true"
          class="mt-2.5 flex items-center justify-end gap-1 text-[10.5px] font-medium text-[#6f6d68]"
        >
          <span class="me-1">{gettext("few")}</span>
          <span
            :for={shade <- [0, 25, 50, 75, 100]}
            class={["size-3 rounded-[3px]", shade(shade, 100)]}
          ></span>
          <span class="ms-1">{gettext("many")}</span>
        </div>
      </figure>
      <div aria-hidden="true">
        <Frame.note>{said(@busiest)}</Frame.note>
      </div>
    </Frame.card>
    """
  end

  defp shade(0, _top), do: "bg-[#f4f3ef]"

  defp shade(count, top) do
    case Frame.share(count, top) do
      share when share <= 25 -> "bg-[#dcdaf7]"
      share when share <= 50 -> "bg-[#b9b6f2]"
      share when share <= 75 -> "bg-[#8b87f0]"
      _most -> "bg-[#5b57d6]"
    end
  end

  defp of_day(week, day),
    do: for({{^day, _clock}, count} <- week, reduce: 0, do: (sum -> sum + count))

  defp day(day, format), do: @monday |> Date.add(day - 1) |> Localized.date(format)

  defp said(nil), do: nil

  defp said({{day, clock}, count}) do
    gettext("Most orders come on {$day} at {$hour}: {$orders} in four weeks.",
      day: day(day, :EEEE),
      hour: Today.clock(clock),
      orders: OrderWords.orders(count)
    )
  end

  defp hour_said(day, clock, count) do
    gettext("{$day}, {$hour}: {$orders}",
      day: day(day, :EEEE),
      hour: Today.clock(clock),
      orders: OrderWords.orders(count)
    )
  end

  defp day_said(week, day) do
    case for({{^day, clock}, count} <- week, do: {count, clock}) do
      [] ->
        gettext("{$day}: no order", day: day(day, :EEEE))

      hours ->
        {_most, clock} = Enum.max(hours)

        gettext("{$day}: {$orders}, the most at {$hour}",
          day: day(day, :EEEE),
          orders: week |> of_day(day) |> OrderWords.orders(),
          hour: Today.clock(clock)
        )
    end
  end
end
