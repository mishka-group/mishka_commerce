# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Extend.HealthCard do
  @moduledoc "How the plugins did in thirty days: the lines of Extend, the runs a day and the errors of one plugin."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Extend.{Health, Points}
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Extend.PluginWords

  @cols "grid grid-cols-[minmax(0,1fr)_130px_110px_100px] gap-2.5 max-[640px]:grid-cols-[minmax(0,1fr)_auto]"
  @parts ["#5b57d6", "#177a53", "#c98a1b", "#3d55b8", "#a23a52", "#6f6d68"]

  @doc "Whether everything runs, or who does not."
  @spec pill([map()]) :: map()
  def pill(plugins) do
    case Enum.find(plugins, &Health.failing?(&1.health)) do
      nil -> Design.pill(:ok, gettext("Running well"))
      %{name: name} -> Design.pill(:bad, gettext("Look at {$plugin}", plugin: name))
    end
  end

  @doc "A line for each plugin that ran, under a bar of the time they take from a buyer."
  @spec lines(map()) :: Phoenix.LiveView.Rendered.t()
  attr(:plugins, :list, required: true)

  def lines(assigns) do
    ran = Enum.filter(assigns.plugins, &(&1.health.runs > 0))
    all = Enum.sum_by(ran, & &1.health.checkout_all_ms)

    assigns = assign(assigns, ran: ran, bar: bar(ran, all), cols: @cols)

    ~H"""
    <div
      :if={@bar != []}
      aria-hidden="true"
      class="mt-3 flex h-2.5 overflow-hidden rounded-[5px] bg-[#f2f1ec]"
    >
      <span
        :for={part <- @bar}
        title={part.tip}
        class="border-e-2 border-white"
        style={"width: #{part.share}%; background: #{part.colour}"}
      ></span>
    </div>
    <p class="mt-1.5 mb-0 text-[11.5px] font-medium text-[#6f6d68]">
      {if @bar == [],
        do: gettext("No plugin takes time from a buyer at the checkout."),
        else: gettext("The bar is the time the plugins take while a buyer waits at the checkout.")}
    </p>
    <div class={[@cols, "mt-2.5 text-[10.5px] font-bold text-[#6f6d68] max-[640px]:hidden"]}>
      <span>{gettext("Plugin")}</span>
      <span class="text-end">{gettext("Failed, of runs")}</span>
      <span class="text-end">{gettext("Time of a run")}</span>
      <span class="text-end">{gettext("At the checkout")}</span>
    </div>
    <div class="mt-1 flex flex-col">
      <.link
        :for={plugin <- @ran}
        navigate={PluginWords.path(plugin.id)}
        class={[@cols, "items-center border-t border-[#f0efea] py-2 no-underline"]}
        data-testid={"commerce-extend-health-#{plugin.id}"}
      >
        <span class="flex min-w-0 items-center gap-2">
          <span
            aria-hidden="true"
            class={[
              "size-2 flex-none rounded-full",
              if(Health.failing?(plugin.health), do: "bg-[#a23a52]", else: "bg-[#177a53]")
            ]}
          ></span>
          <span class="truncate text-[12.5px] font-bold text-[#17161a]">{plugin.name}</span>
        </span>
        <span class={[
          "text-end text-[11.5px] font-semibold",
          if(Health.failing?(plugin.health), do: "text-[#a23a52]", else: "text-[#6f6d68]")
        ]}>
          {PluginWords.failed_of(plugin.health)}
        </span>
        <span class={[
          "text-end text-[12.5px] text-[#17161a] max-[640px]:hidden",
          Components.space_font()
        ]}>
          {PluginWords.took(plugin.health.took_ms)}
        </span>
        <span class={[
          "text-end text-[12.5px] text-[#17161a] max-[640px]:hidden",
          Components.space_font()
        ]}>
          {if plugin.health.checkout_ms,
            do: PluginWords.took(plugin.health.checkout_ms),
            else: gettext("None")}
        </span>
      </.link>
    </div>
    <p :if={@ran == []} class="m-0 border-t border-[#f0efea] py-3 text-xs font-medium text-[#6f6d68]">
      {gettext("No plugin was asked or told anything in thirty days.")}
    </p>
    """
  end

  defp bar(_ran, all) when all <= 0, do: []

  defp bar(ran, all) do
    ran
    |> Enum.filter(&(&1.health.checkout_all_ms > 0))
    |> Enum.sort_by(& &1.health.checkout_all_ms, :desc)
    |> Enum.zip(Stream.cycle(@parts))
    |> Enum.map(fn {plugin, colour} ->
      %{
        share: Float.round(plugin.health.checkout_all_ms / all * 100, 2),
        colour: colour,
        tip: "#{plugin.name}: #{PluginWords.took(plugin.health.checkout_ms)}"
      }
    end)
  end

  @doc "The runs of each of the thirty days, the failed ones in red at their foot."
  @spec days(map()) :: Phoenix.LiveView.Rendered.t()
  attr(:health, :map, required: true)

  def days(assigns) do
    top = assigns.health.days |> Enum.map(& &1.runs) |> Enum.max()

    said =
      gettext("{$failed} runs failed in thirty days",
        failed: PluginWords.failed_of(assigns.health)
      )

    assigns = assign(assigns, top: max(top, 1), said: said)

    ~H"""
    <div role="img" aria-label={@said} class="mt-3 flex h-[54px] items-end gap-[3px]">
      <span
        :for={day <- @health.days}
        title={"#{Localized.date(day.day)}: #{Localized.number(day.runs)}"}
        class="flex min-w-0 flex-1 flex-col justify-end overflow-hidden rounded-[2px] bg-[#6d69e6]"
        style={"height: #{max(div(day.runs * 100, @top), if(day.runs > 0, do: 4, else: 2))}%#{if day.runs == 0, do: "; opacity: .18"}"}
      >
        <span
          :if={day.failed > 0}
          class="block w-full bg-[#a23a52]"
          style={"height: #{max(div(day.failed * 100, day.runs), 8)}%"}
        ></span>
      </span>
    </div>
    <div class="mt-[5px] flex justify-between text-[10.5px] font-medium text-[#6f6d68]">
      <span>{Localized.date(hd(@health.days).day)}</span>
      <span>{gettext("runs a day")}</span>
      <span>{gettext("today")}</span>
    </div>
    """
  end

  @doc "What failed, the last one first: when it ran, the name of the error, how often."
  @spec failures(map()) :: Phoenix.LiveView.Rendered.t()
  attr(:health, :map, required: true)

  def failures(assigns) do
    ~H"""
    <div
      :for={failure <- @health.failures}
      class="border-t border-[#f0efea] py-2.5"
      data-testid="commerce-module-failure"
    >
      <div class="flex flex-wrap items-baseline justify-between gap-x-3 gap-y-0.5">
        <bdi
          dir="ltr"
          class={["text-[11.5px] text-[#a23a52] [overflow-wrap:anywhere]", Components.mono_font()]}
        >{failure.failure}</bdi>
        <span class={["text-[12.5px] text-[#17161a]", Components.space_font()]}>
          {times(failure.count)}
        </span>
      </div>
      <div class="mt-0.5 text-[11px] font-medium text-[#6f6d68]">
        {gettext("{$where}, last {$when}",
          where: where(failure.event),
          when: Localized.ago(failure.last_at)
        )}
      </div>
    </div>
    """
  end

  defp where(event) do
    if Points.sort(event),
      do: Points.words(event),
      else: gettext("In its own function {$name}", name: event)
  end

  defp times(count) do
    gettext(".input {$count :number}\n.match $count\none {{{$count} time}}\n* {{{$count} times}}",
      count: count
    )
  end
end
