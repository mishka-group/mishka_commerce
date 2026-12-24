# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Buyers.SegmentCells do
  @moduledoc "What the list of segments and the list of who is in one draw and ask."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Buyers.{List, SegmentWords}
  alias MishkaCommerceWeb.Parts.Offers
  alias MishkaCommerceWeb.UIAdapter

  @page "/admin/dashboard/commerce/segments"

  @doc "The page with this segment picked."
  @spec path(map()) :: String.t()
  def path(%{id: id}), do: "#{@page}?seg=#{id}"

  @doc """
  How many buyers fit what the form asks for now. That nobody does is a warning. Its place is there from the start and as high as any
  of its sentences, so the boxes under it stay where they are while a person types.
  """
  @spec fits(map(), map()) :: Phoenix.LiveView.Rendered.t()
  def fits(assigns, state) do
    assigns = assign(assigns, count: SegmentWords.fits(state), new?: state.mode == :create)

    ~H"""
    <div :if={@new?} class="mb-4 min-h-[62px] sm:min-h-[46px]" data-testid="commerce-segment-fits">
      <UIAdapter.alert
        type={(@count == 0 && :warning) || :info}
        content={SegmentWords.fitting(@count)}
      />
    </div>
    """
  end

  @spec note(map()) :: String.t()
  def note(%{note: note}), do: note || gettext("No note")

  @doc "The conditions, joined by \"and\"."
  @spec who(map()) :: Phoenix.LiveView.Rendered.t()
  def who(segment) do
    assigns = %{__changed__: nil, words: SegmentWords.joined(segment)}

    ~H"""
    <span class="block text-[12px] font-semibold text-[#5c5a54]"><bdi>{@words}</bdi></span>
    """
  end

  @doc "How many fit now, and which part of all buyers that is."
  @spec now(map()) :: Phoenix.LiveView.Rendered.t()
  def now(%{standing: %{now: now, all: all}}) do
    assigns = %{__changed__: nil, now: now, all: all, share: share(now, all)}

    ~H"""
    <span class={["block text-[13.5px] font-semibold text-[#17161a]", Components.space_font()]}>
      {Localized.number(@now)}
    </span>
    <Components.meter
      value={@now}
      max={max(@all, 1)}
      label={gettext("Of all buyers")}
      shown={@share}
      class="my-1 h-1.5 w-full max-w-[110px]"
    />
    <span class="block text-[11px] font-medium text-[#6f6d68]">
      {gettext("{$share} of all", share: @share)}
    </span>
    """
  end

  @doc "A part of a whole, as a percent."
  @spec share(non_neg_integer(), non_neg_integer()) :: String.t()
  def share(part, all), do: Localized.number(part / max(all, 1), format: :percent)

  @doc "How many of them take emails."
  @spec mail(map()) :: Phoenix.LiveView.Rendered.t()
  def mail(%{standing: %{now: now, mail: mail}}) do
    assigns = %{__changed__: nil, words: mail_words(now, mail)}

    ~H"""
    <span class="block text-[12px] font-semibold text-[#5c5a54]">{@words}</span>
    """
  end

  defp mail_words(0, _mail), do: gettext("nobody yet")

  defp mail_words(now, mail),
    do: gettext("{$mail} of {$count}", mail: mail, count: now)

  @doc "The discounts that are only for it."
  @spec used_in(map()) :: Phoenix.LiveView.Rendered.t()
  def used_in(%{discounts: discounts}) do
    {shown, more} = Enum.split(discounts, 2)
    assigns = %{__changed__: nil, shown: shown, more: length(more)}

    ~H"""
    <span :if={@shown == []} class="text-[11.5px] font-medium text-[#6f6d68]">
      {gettext("Not used yet")}
    </span>
    <span class="flex min-w-0 flex-wrap items-center gap-1.5">
      <Components.chip :for={discount <- @shown} icon={Offers.List.icon(discount.kind)}>
        <bdi class="truncate">{discount.name}</bdi>
      </Components.chip>
      <span :if={@more > 0} class="text-[11px] font-bold text-[#6f6d68]">+{@more}</span>
    </span>
    """
  end

  ## Who is in one

  @spec buyer_path(map()) :: String.t()
  def buyer_path(%{customer_id: id}), do: List.path(id)

  @spec buyer(map()) :: Phoenix.LiveView.Rendered.t()
  def buyer(%{customer: customer}) do
    assigns = %{
      __changed__: nil,
      name: customer.name || "",
      email: Helpers.readable(customer.email)
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-2.5">
      <Components.avatar name={@name} size={30} />
      <span class="min-w-0">
        <span class="block truncate text-[13px] font-bold text-[#17161a]"><bdi>{@name}</bdi></span>
        <span class="block truncate text-[11px] font-medium text-[#6f6d68] max-[980px]:whitespace-normal">
          <bdi>{@email}</bdi>
        </span>
      </span>
    </span>
    """
  end

  @spec place(map()) :: Phoenix.LiveView.Rendered.t()
  def place(%{customer: customer}), do: List.place(customer)

  @spec takes_mail(map()) :: Phoenix.LiveView.Rendered.t()
  def takes_mail(%{customer: customer}), do: List.mail(customer)

  @doc "The members of the segment the page named, and nobody's when it named none."
  @spec of_segment(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def of_segment(query, id, _state), do: Ash.Query.filter(query, segment_id == ^id)

  ## Filters and words

  @spec order_options() :: [{String.t(), String.t()}]
  def order_options,
    do: [{gettext("In use first"), "used"}, {gettext("A to Z"), "name"}]

  @doc "Puts the list in one of `order_options/0`. The largest first goes by the members as they were last written down."
  @spec ordered(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def ordered(query, "used", _state),
    do: Ash.Query.sort(query, [discounts_count: :desc], prepend?: true)

  def ordered(query, "name", _state), do: Ash.Query.sort(query, [name: :asc], prepend?: true)
  def ordered(query, _largest, _state), do: query

  @spec more() :: String.t()
  def more, do: gettext("Show more")

  @spec empty_text() :: String.t()
  def empty_text,
    do: gettext("Save a group of buyers as a few conditions. It fills itself.")
end
