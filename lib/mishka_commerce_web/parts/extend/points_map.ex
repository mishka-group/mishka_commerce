# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Extend.PointsMap do
  @moduledoc """
  "Where plugins plug in" on Extend and the events of the server on Developers: the names of
  `MishkaCommerce.Extend.Points` with the plugins that are on them in what the reader sees.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Events
  alias MishkaCommerce.Extend.{PluginRow, Points}
  alias MishkaCommerceWeb.Components

  @typedoc "A name with its words, the page it is on, and who joins there."
  @type point :: %{
          name: String.t(),
          sort: Points.sort(),
          words: String.t(),
          group: String.t(),
          by: [String.t()],
          now: boolean()
        }

  @doc "Every name of Commerce, with the names of the `plugins` that join there and are on."
  @spec all([PluginRow.t()]) :: [point()]
  def all(plugins) do
    joined =
      for %{parts: parts, name: name} = plugin <- plugins,
          PluginRow.on_somewhere?(plugin),
          %{event: event} <- parts,
          uniq: true,
          do: {event, name}

    by = Enum.group_by(joined, &elem(&1, 0), &elem(&1, 1))

    for name <- Points.all() do
      %{
        name: name,
        sort: Points.sort(name),
        words: Points.words(name),
        group: group(name),
        by: Map.get(by, name, []),
        now: Points.now?(name)
      }
    end
  end

  defp group(name) do
    case Events.place(name) do
      {:ok, %{page: page}} -> Points.page_name(page)
      :error -> gettext("Lists a plugin adds to")
    end
  end

  @doc "The places and the lists of `points` that `show` and the typed `text` leave."
  @spec slots([point()], String.t(), String.t()) :: [point()]
  def slots(points, show, text) do
    sought = text |> String.trim() |> String.downcase()

    for %{sort: sort} = point when sort in [:place, :list] <- points,
        show == "all" or show == "filled" == (point.by != []),
        sought == "" or String.contains?(searched(point), sought),
        do: point
  end

  defp searched(point),
    do: String.downcase(Enum.join([point.name, point.words, point.group | point.by], " "))

  @doc "The questions and the notices, those a plugin is on first."
  @spec moments([point()]) :: [point()]
  def moments(points) do
    points
    |> Enum.filter(&(&1.sort in [:question, :notice]))
    |> Enum.sort_by(&{&1.by == [], not &1.now, &1.name})
  end

  @doc "A place of a page or a list, in the card of its group."
  @spec slot(map()) :: Phoenix.LiveView.Rendered.t()
  attr(:point, :map, required: true)

  def slot(assigns) do
    ~H"""
    <div class="mt-2 border-t border-[#ecebe6] pt-2">
      <bdi
        dir="ltr"
        class={["block text-[10.5px] text-[#17161a] [overflow-wrap:anywhere]", Components.mono_font()]}
      >{@point.name}</bdi>
      <div class={["mt-0.5 text-[10.5px] font-bold", tone(@point)]}>{by(@point)}</div>
      <div class="mt-0.5 text-[11px] font-medium text-[#6f6d68]">{@point.words}</div>
    </div>
    """
  end

  @doc "A moment of the server: its name, who listens, and what a plugin may do there."
  @spec moment(map()) :: Phoenix.LiveView.Rendered.t()
  attr(:point, :map, required: true)

  def moment(assigns) do
    ~H"""
    <div class="border-t border-[#f0efea] py-2">
      <div class="flex flex-wrap items-baseline justify-between gap-x-2 gap-y-0.5">
        <bdi
          dir="ltr"
          class={["text-[10.5px] text-[#17161a] [overflow-wrap:anywhere]", Components.mono_font()]}
        >{@point.name}</bdi>
        <span class={["text-[10.5px] font-bold", tone(@point)]}>{by(@point)}</span>
      </div>
      <div class="mt-0.5 text-[11px] font-medium text-[#6f6d68]">
        <span class="font-bold text-[#3a382f]">{@point.words}.</span> {Points.may(@point.name)}
      </div>
    </div>
    """
  end

  @doc "The same as a card, for Developers."
  @spec moment_card(map()) :: Phoenix.LiveView.Rendered.t()
  attr(:point, :map, required: true)

  def moment_card(assigns) do
    ~H"""
    <Components.block class="px-[13px] py-[11px]">
      <bdi
        dir="ltr"
        class={["block text-[11px] text-[#17161a] [overflow-wrap:anywhere]", Components.mono_font()]}
      >{@point.name}</bdi>
      <div class="mt-[3px] text-[12.5px] font-bold text-[#17161a]">{@point.words}</div>
      <div class="text-[11px] font-medium text-[#6f6d68]">{Points.may(@point.name)}</div>
      <div class={["mt-1.5 text-[10.5px] font-bold", tone(@point)]}>{by(@point)}</div>
    </Components.block>
    """
  end

  defp by(%{now: false}), do: gettext("Not used by Commerce yet")
  defp by(%{by: []}), do: gettext("Nobody yet")
  defp by(%{by: names}), do: MishkaCmsCore.Localized.list(names)

  defp tone(%{by: [_first | _more], now: true}), do: "text-[#4f4bcc]"
  defp tone(_nobody), do: "text-[#6f6d68]"
end
