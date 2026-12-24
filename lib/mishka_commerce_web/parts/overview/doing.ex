# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Doing do
  @moduledoc """
  "How the shop is doing": five numbers of a span of days (`MishkaCommerce.Numbers.Span`), each with its change against the span
  before, and the one that is pressed drawn over time. The span is in the address of the page (`?range=`). With more than one
  currency a switch chooses whose numbers are drawn, as two are never added up.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.{Amount, Numbers}
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Overview.Frame

  @drawn ~w(sales orders average units refunds)

  @doc false
  @spec load(map(), map(), map()) :: map() | :failed
  def load(user, _config, %{span: span}), do: Frame.read(Numbers, :span, [user, span])

  @impl true
  def mount(socket), do: {:ok, assign(socket, draw: "sales", before?: true, currency: nil)}

  @impl true
  def handle_event("draw", %{"option" => draw}, socket) when draw in @drawn,
    do: {:noreply, assign(socket, :draw, draw)}

  def handle_event("currency", %{"option" => currency}, socket),
    do: {:noreply, assign(socket, :currency, currency)}

  def handle_event("before", _params, socket),
    do: {:noreply, update(socket, :before?, &(!&1))}

  def handle_event("span", %{"option" => span}, socket) do
    send(self(), {:commerce_overview_range, span})
    {:noreply, socket}
  end

  def handle_event(_another, _params, socket), do: {:noreply, socket}

  @doc "Draws the card, or as a component what is in it."
  @impl true
  def render(%{widget: widget, data: data} = assigns) when not is_map_key(assigns, :myself) do
    assigns = assign(assigns, widget: widget, data: data)

    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="trend"
      sub={@data != :failed && days(@data.span)}
    >
      <.live_component module={__MODULE__} id="commerce-overview-doing" numbers={@data} />
    </Frame.card>
    """
  end

  def render(%{numbers: %{totals: totals, were: were} = numbers} = assigns) do
    index = Enum.find_index(totals, &(&1.currency == assigns.currency)) || 0
    now = Enum.at(totals, index)
    before = Enum.at(were, index)

    assigns =
      assign(assigns,
        now: now,
        was: before,
        currencies: Enum.map(totals, &%{value: &1.currency, label: &1.currency}),
        points: points(numbers.points[now.currency], numbers.span, assigns.draw),
        past: points(numbers.before[now.currency], numbers.span, assigns.draw),
        best: best(numbers.points[now.currency], assigns.draw)
      )

    ~H"""
    <div class="min-w-0">
      <div class="mb-3.5 flex flex-wrap items-center gap-2">
        <Components.segmented
          options={spans()}
          value={@numbers.span.name}
          event="span"
          target={@myself}
          label={gettext("Which days")}
          testid="commerce-overview-range"
        />
        <Components.segmented
          :if={length(@currencies) > 1}
          options={@currencies}
          value={@now.currency}
          event="currency"
          target={@myself}
          label={gettext("Which currency")}
          testid="commerce-overview-currency"
        />
        <button
          type="button"
          phx-click="before"
          phx-target={@myself}
          aria-pressed={to_string(@before?)}
          class={[
            "mk-b2 ms-auto h-8 cursor-pointer rounded-[10px] border px-3 text-[11.5px] font-bold max-[640px]:h-11",
            (@before? && "border-[#dcdaf7] bg-[#f2f1fc] text-[#4f4bcc]") ||
              "border-[#ecebe6] bg-white text-[#5c5a54]"
          ]}
          data-testid="commerce-overview-before"
        >
          {gettext("The days before")}
        </button>
      </div>
      <div
        role="group"
        aria-label={gettext("Which number is drawn")}
        class="mb-4 grid grid-cols-[repeat(auto-fit,minmax(110px,1fr))] gap-2 max-[640px]:grid-cols-2"
      >
        <button
          :for={{key, label} <- drawn()}
          type="button"
          phx-click="draw"
          phx-value-option={key}
          phx-target={@myself}
          aria-pressed={to_string(@draw == key)}
          class={[
            "min-w-0 cursor-pointer rounded-xl border px-3 py-2.5 text-start",
            (@draw == key && "border-[#b9b6f2] bg-[#f7f6fe]") || "border-[#ecebe6] bg-white mk-b2"
          ]}
          data-testid={"commerce-overview-doing-#{key}"}
        >
          <span class="block text-[10.5px] font-bold text-[#6f6d68]">{label}</span>
          <span class={[
            "block text-[15px] font-semibold text-[#17161a] [overflow-wrap:anywhere]",
            Components.space_font()
          ]}>
            {Frame.shown(value(@now, key))}
          </span>
          <Frame.change
            now={value(@now, key) || 0}
            before={value(@was, key) || 0}
            less_is_good={key == "refunds"}
          />
        </button>
      </div>
      <Components.line_chart
        points={@points}
        before={if(@before?, do: @past, else: [])}
        label={gettext("{$number}, {$days}", number: label(@draw), days: days(@numbers.span))}
        ticks={ticks(@points, @before? && @past)}
        last={gettext("today, still counting")}
        testid="commerce-overview-doing-chart"
      />
      <Frame.note :if={@best}>{@best}</Frame.note>
    </div>
    """
  end

  defp spans do
    [
      %{value: "week", label: gettext("7 days")},
      %{value: "month", label: gettext("30 days")},
      %{value: "quarter", label: gettext("13 weeks")},
      %{value: "year", label: gettext("12 months")}
    ]
  end

  defp drawn do
    [
      {"sales", gettext("Sales")},
      {"orders", gettext("Orders")},
      {"average", gettext("Average order")},
      {"units", gettext("Units")},
      {"refunds", gettext("Given back")}
    ]
  end

  defp label(key), do: drawn() |> List.keyfind(key, 0) |> elem(1)

  defp days(span) do
    gettext("{$from} to {$till}, today still counting",
      from: Localized.date(span.from),
      till: Localized.date(span.till)
    )
  end

  defp value(totals, "sales"), do: totals.sales
  defp value(totals, "orders"), do: totals.orders
  defp value(totals, "average"), do: Numbers.average(totals)
  defp value(totals, "units"), do: totals.units
  defp value(totals, "refunds"), do: totals.refunds

  defp points(rows, span, draw) do
    for row <- rows do
      number = value(row, draw)

      %{
        label: day(row.day, span),
        value: max(Frame.height(number || 0), 0),
        number: number || 0,
        shown: Frame.shown(number)
      }
    end
  end

  defp ticks(points, past) do
    case Enum.max_by(points ++ (past || []), & &1.value) do
      %{value: value} when value <= 0 -> []
      %{number: top} -> Enum.map([3, 2, 1, 0], &(top |> third(&1) |> Frame.shown()))
    end
  end

  defp third(%Money{} = top, thirds),
    do: top |> Money.mult!(Decimal.div(thirds, 3)) |> Amount.round()

  defp third(top, thirds), do: Float.round(top * thirds / 3, 1)

  defp day(day, %{by: :month}), do: Localized.date(day, :yMMM)
  defp day(day, %{by: :week}), do: gettext("Week of {$day}", day: Localized.date(day, :MMMd))
  defp day(day, _by_day), do: Localized.date(day, :MMMd)

  defp best(rows, draw) when draw in ["sales", "orders", "units"] do
    row = Enum.max_by(rows, &Frame.height(value(&1, draw)))

    if Frame.height(value(row, draw)) > 0 do
      gettext("The best was {$day}, with {$number}.",
        day: Localized.date(row.day),
        number: Frame.shown(value(row, draw))
      )
    end
  end

  defp best(_rows, _draw), do: nil
end
