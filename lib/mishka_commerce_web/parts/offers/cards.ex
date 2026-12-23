# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Offers.Cards do
  @moduledoc """
  What the pages of the discounts draw of their own: what each one brought, the days, and a cart at the checkout.

  "This code" are no words for a discount that has none.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Offers.Kinds
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Offers.{List, Moves, Words}
  alias MishkaCommerceWeb.Shared.StoreName

  @doc "The discounts that brought the most, each with its sales and what it gave away on one scale."
  attr(:rows, :list, required: true, doc: "`MishkaCommerce.Offers.Figures.numbers/1`'s `best`")
  attr(:currency, :string, required: true)
  attr(:stores?, :boolean, default: false, doc: "whether each row says its store")

  @spec brought(map()) :: Phoenix.LiveView.Rendered.t()
  def brought(assigns) do
    assigns = assign(assigns, :top, Enum.max([1 | Enum.map(assigns.rows, & &1.sales)]))

    ~H"""
    <ul class="m-0 flex list-none flex-col gap-3.5 p-0" data-testid="commerce-discounts-brought-rows">
      <li
        :for={%{discount: discount, sales: sales, given: given} <- @rows}
        class="relative grid grid-cols-[minmax(0,210px)_minmax(0,1fr)_auto] items-center gap-x-4 gap-y-1.5 max-[640px]:grid-cols-[minmax(0,1fr)_auto]"
      >
        <span class="min-w-0">
          <.link
            navigate={List.path(discount)}
            class="block truncate text-[12.5px] font-bold text-[#17161a] no-underline after:absolute after:inset-0 after:content-[''] hover:text-[#4f4bcc]"
          >
            <bdi>{discount.code || discount.name}</bdi>
          </.link>
          <span class="block truncate text-[11px] font-medium text-[#6f6d68]">
            {Kinds.gives(discount)}<bdi :if={@stores?}> · {StoreName.of(discount.site_id)}</bdi>
          </span>
        </span>
        <span
          aria-hidden="true"
          class="flex flex-col gap-1 max-[640px]:order-3 max-[640px]:col-span-2"
        >
          <span class="block h-2.5 rounded-full bg-[#6d69e6]" style={"width: #{share(sales, @top)}%"}></span>
          <span class="block h-1.5 rounded-full bg-[#c98a1b]" style={"width: #{share(given, @top)}%"}></span>
        </span>
        <span class="text-end">
          <span class={["block text-[13px] font-semibold text-[#17161a]", Components.space_font()]}>
            {Words.money(sales, @currency)}
          </span>
          <span class="block text-[11px] font-medium text-[#6f6d68]">{paid(given, sales, @currency)}</span>
        </span>
      </li>
    </ul>
    <div class="mt-4 flex flex-wrap items-center gap-4 text-[11px] font-semibold text-[#6f6d68]">
      <span class="inline-flex items-center gap-1.5">
        <span aria-hidden="true" class="size-2.5 rounded-[3px] bg-[#6d69e6]"></span>
        {gettext("Sales with it")}
      </span>
      <span class="inline-flex items-center gap-1.5">
        <span aria-hidden="true" class="size-2.5 rounded-[3px] bg-[#c98a1b]"></span>
        {gettext("Given away")}
      </span>
    </div>
    """
  end

  defp share(value, top), do: Float.round(max(value, 0) / top * 100, 1)

  defp paid(given, sales, currency) when given > 0 do
    gettext("{$amount} given, ×{$times}",
      amount: Words.money(given, currency),
      times: List.times(sales, given)
    )
  end

  defp paid(_nothing, _sales, _currency), do: gettext("nothing given away")

  @doc "The uses of the last 30 days as bars, the best day strong."
  attr(:days, :list, required: true, doc: "`MishkaCommerce.Offers.Figures.by_day/2`")

  @spec days(map()) :: Phoenix.LiveView.Rendered.t()
  def days(assigns) do
    {best, most} = Enum.max_by(assigns.days, &elem(&1, 1))
    assigns = assign(assigns, best: best, most: most)

    ~H"""
    <div
      role="img"
      aria-label={
        gettext("Uses of the last 30 days. Best day: {$day}, {$times}.",
          day: Localized.date(@best),
          times: List.used_words(@most, nil)
        )
      }
      class="flex h-[120px] items-end gap-[3px]"
      data-testid="commerce-discount-days"
    >
      <span
        :for={{day, uses} <- @days}
        title={Localized.date(day) <> ": " <> List.used_words(uses, nil)}
        class="flex h-full min-w-0 flex-1 items-end"
      >
        <span
          class={[
            "block w-full rounded-t-[3px]",
            (uses == 0 && "bg-[#f2f1ec]") || (day == @best && "bg-[#4f4bcc]") || "bg-[#b9b6f2]"
          ]}
          style={"height: #{if uses == 0, do: 3, else: max(share(uses, @most), 6)}%"}
        ></span>
      </span>
    </div>
    <div class="mt-2 flex justify-between text-[10.5px] font-semibold text-[#6f6d68]">
      <span>{Localized.date(elem(hd(@days), 0))}</span>
      <span>{gettext("Today")}</span>
    </div>
    """
  end

  @doc "The pill of the best day."
  attr(:days, :list, required: true)

  @spec best_day(map()) :: Phoenix.LiveView.Rendered.t()
  def best_day(assigns) do
    ~H"""
    <Components.pill entry={best_entry(@days)} testid="commerce-discount-best-day" />
    """
  end

  defp best_entry(days) do
    case Enum.max_by(days, &elem(&1, 1)) do
      {_day, 0} ->
        Design.pill(:mute, gettext("Not used"))

      {day, uses} ->
        words =
          gettext("Best day: {$day}, {$times}",
            day: Localized.date(day),
            times: List.used_words(uses, nil)
          )

        Design.pill(:info, words)
    end
  end

  @doc "A cart as the checkout shows it, with the discount and without."
  attr(:applied, :any, required: true, doc: "a `MishkaCommerce.Offers.Applied`")
  attr(:discount, :any, required: true)
  attr(:cart, :any, required: true)

  @spec checkout(map()) :: Phoenix.LiveView.Rendered.t()
  def checkout(%{applied: applied, cart: cart, discount: %{id: id} = discount} = assigns) do
    counts? = Enum.any?(applied.parts, &(&1.discount_id == id))
    before = applied.items_minor + (cart.delivery_minor || 0)

    assigns =
      assign(assigns,
        before: before,
        saved: before - applied.total_minor,
        message: said(applied, counts?, discount)
      )

    ~H"""
    <Components.block testid="commerce-discount-checkout">
      <div class="text-[11px] font-bold text-[#6f6d68]">{gettext("At the checkout")}</div>
      <div class="mt-2 flex h-10 items-center justify-between gap-3 rounded-[10px] border border-[#ecebe6] bg-white px-3">
        <span class={["truncate text-[12.5px] font-bold text-[#17161a]", Components.mono_font()]}>
          <bdi>{@discount.code || gettext("no code needed")}</bdi>
        </span>
        <span class="text-[11px] font-bold text-[#6f6d68]">
          {(@discount.automatic && gettext("by itself")) || gettext("typed by the buyer")}
        </span>
      </div>
      <p
        :if={@message}
        role="status"
        class={["mt-2 mb-0 text-[12px] font-bold", Design.tone(elem(@message, 0)).fg]}
        data-testid="commerce-discount-message"
      >
        {elem(@message, 1)}
      </p>
      <div class="mt-2">
        <Components.facts lines testid="commerce-discount-sums">
          <:fact label={gettext("Items")}>
            {Words.money(@applied.items_minor, @applied.currency)}
          </:fact>
          <:fact :for={part <- @applied.parts} :if={part.amount_minor > 0} label={part.name}>
            {Words.money(-part.amount_minor, @applied.currency)}
          </:fact>
          <:fact label={gettext("Delivery")}>
            {(@applied.delivery_minor == 0 && free(@applied)) ||
              Words.money(@applied.delivery_minor, @applied.currency)}
          </:fact>
          <:fact :if={@saved > 0} label={gettext("Without any discount")}>
            {Words.money(@before, @applied.currency)}
          </:fact>
          <:fact label={gettext("Total")}>
            <span
              class={["text-[15px]", Components.space_font()]}
              data-testid="commerce-discount-total"
            >
              {Words.money(@applied.total_minor, @applied.currency)}
            </span>
          </:fact>
        </Components.facts>
      </div>
    </Components.block>
    """
  end

  defp free(%{delivery_off_minor: off, currency: currency}) when off > 0,
    do: gettext("Free, {$amount} less", amount: Words.money(off, currency))

  defp free(_never_charged), do: gettext("Free")

  defp said(%{why_not: %{reason: reason}}, _counts?, %{automatic: true} = discount)
       when reason in [:draft, :off, :scheduled, :idle, :ended, :used_up],
       do: {:warn, Moves.stands(discount)}

  defp said(%{why_not: %{told_staff: sentence}}, _counts?, _discount), do: {:warn, sentence}

  defp said(%{delivery_off_minor: off, off_minor: 0}, true, _discount) when off > 0,
    do: {:ok, gettext("Delivery is free for this cart.")}

  defp said(applied, true, _discount) do
    saved = Words.money(applied.off_minor + applied.delivery_off_minor, applied.currency)
    {:ok, gettext("The buyer saves {$amount}.", amount: saved)}
  end

  defp said(_applied, false, _discount), do: {:warn, gettext("It does not count for this cart.")}
end
