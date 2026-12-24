# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.OrderRow do
  @moduledoc """
  The cells of an order in a list (`MishkaCommerce.Orders.Fragments.OrderTable`). They read what the row has and ask nothing.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.OrderWords
  alias MishkaCommerceWeb.Templates.Columns.Person

  @shown 3

  @doc "Its number with its marks, and how long it waits when that is long."
  @spec number(map()) :: Phoenix.LiveView.Rendered.t()
  def number(order) do
    {late, age} = OrderWords.age(order)

    assigns = %{
      __changed__: nil,
      number: order.number,
      marks: marks(order),
      late?: late == :late,
      age: age || MishkaCmsCore.Localized.ago(order.placed_at)
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-1.5">
      <span class={["truncate text-[12.5px] font-bold text-[#17161a]", Components.mono_font()]}>
        <bdi>{@number}</bdi>
      </span>
      <span :for={{icon, words, tone} <- @marks} title={words} class={["inline-flex", tone]}>
        <Components.glyph name={icon} size={13} /><span class="sr-only">{words}</span>
      </span>
    </span>
    <span class={[
      "block truncate text-[11px]",
      (@late? && "font-bold text-[#a23a52]") || "font-medium text-[#6f6d68]"
    ]}>
      {@age}
    </span>
    """
  end

  defp marks(order) do
    [
      order.test && {"beaker", gettext("A test order"), "text-[#8a5a00]"},
      (order.risk in [:elevated, :highest] and order.risk_answered_at == nil) &&
        {"shield", gettext("The payment looks risky"), "text-[#a23a52]"},
      order.picked_up && {"store", gettext("The buyer picks it up"), "text-[#4f4bcc]"}
    ]
    |> Enum.filter(& &1)
  end

  @doc "Whom it is for, and where it goes."
  @spec buyer(map()) :: Phoenix.LiveView.Rendered.t()
  def buyer(order) do
    name = OrderWords.buyer(order)

    assigns = %{
      __changed__: nil,
      name: name,
      tone: Person.tone(name),
      place: OrderWords.place(order)
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-2.5">
      <Components.avatar name={@name} tone={@tone} size={30} />
      <span class="min-w-0">
        <span class="block truncate text-[12.5px] font-bold text-[#17161a]"><bdi>{@name}</bdi></span>
        <span :if={@place} class="block truncate text-[11px] font-medium text-[#6f6d68]">
          <bdi>{@place}</bdi>
        </span>
      </span>
    </span>
    """
  end

  attr(:line, :map, required: true)
  attr(:size, :integer, default: 44)
  attr(:class, :any, default: nil)

  @doc "The picture of a line of an order, wherever one is drawn: how it was sold."
  @spec picture(map()) :: Phoenix.LiveView.Rendered.t()
  def picture(assigns) do
    ~H"""
    <Components.swatch look={@line.look} size={@size} class={@class} />
    """
  end

  @doc """
  The first pictures and the first line of it, how many more there are, and its code. On the page of a product it is what the order
  took of that product.
  """
  @spec items(map(), map()) :: Phoenix.LiveView.Rendered.t()
  def items(%{lines: lines} = order, %{filter_values: %{bought: product_id}}) do
    case Enum.filter(lines, &(&1.product_id == product_id)) do
      [] -> items(order)
      took -> items(%{order | lines: Enum.map(took, &by_its_options/1)})
    end
  end

  def items(order, _every_order), do: items(order)

  defp items(%{lines: lines} = order) do
    [first | more] = lines = Enum.sort_by(lines, & &1.position)

    assigns = %{
      __changed__: nil,
      pictures: Enum.take(lines, @shown),
      first: called(first),
      more: length(more),
      count: OrderWords.items(Enum.sum_by(lines, & &1.quantity)),
      code: order.discount_code
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-2.5">
      <span class="flex flex-none -space-x-2.5 rtl:space-x-reverse" aria-hidden="true">
        <.picture :for={line <- @pictures} line={line} size={30} class="ring-2 ring-white" />
      </span>
      <span class="min-w-0">
        <span class="block truncate text-[12.5px] font-semibold text-[#17161a]">
          <bdi>{@first}</bdi>
          <span :if={@more > 0} class="font-bold text-[#6f6d68]">{gettext("+{$count} more",
            count: @more
          )}</span>
        </span>
        <span class="block truncate text-[11px] font-medium text-[#6f6d68]">
          {Bidi.dotted([@count, @code])}
        </span>
      </span>
    </span>
    """
  end

  defp by_its_options(%{variant_name: "" <> options} = line) when options != "",
    do: %{line | name: options}

  defp by_its_options(line), do: line

  defp called(%{name: name, quantity: 1}), do: name
  defp called(%{name: name, quantity: quantity}), do: "#{quantity} × #{name}"

  @doc "What it costs and how it was paid, pale when nothing was."
  @spec total(map()) :: Phoenix.LiveView.Rendered.t()
  def total(order) do
    assigns = %{
      __changed__: nil,
      total: Amount.words(order.total),
      way: OrderWords.way(order.payment_way, order.site_id),
      pale?: order.payment_state == :failed or order.state == :ended
    }

    ~H"""
    <span class={[
      "block truncate text-[13px] font-semibold",
      Components.space_font(),
      (@pale? && "text-[#8a877f] line-through") || "text-[#17161a]"
    ]}>
      {@total}
    </span>
    <span class="block truncate text-[11px] font-medium text-[#6f6d68]">{@way}</span>
    """
  end

  @doc "How its money stands."
  @spec payment(map()) :: Phoenix.LiveView.Rendered.t()
  def payment(order), do: pill(OrderWords.payment(order))

  @doc "How far it is."
  @spec delivery(map()) :: Phoenix.LiveView.Rendered.t()
  def delivery(order), do: pill(OrderWords.delivery(order))

  defp pill(entry) do
    assigns = %{__changed__: nil, entry: entry}

    ~H"""
    <Components.pill entry={@entry} />
    """
  end

  @doc "What a row is read out as."
  @spec label(map()) :: String.t()
  def label(order),
    do:
      gettext("Order {$number} of {$buyer}", number: order.number, buyer: OrderWords.buyer(order))
end
