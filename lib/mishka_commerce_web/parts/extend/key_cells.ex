# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Extend.KeyCells do
  @moduledoc "The cells of the API keys on Developers, and the words of the form that makes one (`MishkaCommerce.Extend.ApiKey`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Extend.{Keys, Rights}
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Shared.DoneBy

  @month 30
  @day 86_400

  @doc "What the key is called and how it reads: its beginning and its last four letters."
  @spec name(map()) :: Phoenix.LiveView.Rendered.t()
  def name(key) do
    assigns = %{__changed__: nil, name: key.name, mask: Keys.mask(key), tone: tone(key)}

    ~H"""
    <span class="flex min-w-0 items-center gap-[11px]">
      <Components.tile icon="key" tone={@tone} size={32} />
      <span class="min-w-0">
        <bdi class="block truncate text-[12.5px] font-bold text-[#17161a]">{@name}</bdi>
        <bdi class={["block truncate text-[10.5px] text-[#6f6d68]", Components.mono_font()]}>{@mask}</bdi>
      </span>
    </span>
    """
  end

  defp tone(key) do
    if key.live and not stale?(key), do: :info, else: :warn
  end

  @doc "What it may do, the rights that change something in another colour, and those its maker lost struck through with a word why."
  @spec rights(map()) :: Phoenix.LiveView.Rendered.t()
  def rights(%{rights: rights, lost: lost}) do
    assigns = %{__changed__: nil, rights: rights, lost: lost}

    ~H"""
    <span class="flex min-w-0 flex-wrap gap-[5px]">
      <span
        :for={right <- @rights}
        title={right}
        class={[
          "rounded-[7px] border px-2 py-0.5 text-[10.5px] font-semibold whitespace-nowrap",
          if(Rights.changes?(right),
            do: "border-[#f3e3b8] bg-[#fdf8ea] text-[#6b4a00]",
            else: "border-[#ecebe6] bg-[#faf9f6] text-[#3a382f]"
          ),
          right in @lost && "line-through opacity-60"
        ]}
      >
        {Rights.label(right)}
      </span>
      <span :if={@lost != []} class="block w-full text-[11px] font-semibold text-[#a23a52]">
        {why(@rights -- @lost)}
      </span>
    </span>
    """
  end

  defp why([]),
    do: gettext("It opens nothing: who made it is gone, or may not do this any more.")

  defp why(_some_left),
    do: gettext("Who made it may not do what is struck out, so the key may not either.")

  @doc "Who made it and when."
  @spec made(map()) :: Phoenix.LiveView.Rendered.t()
  def made(%{made_by: by, inserted_at: at}),
    do: two(DoneBy.who(by) || DoneBy.who(:system), gettext("made {$ago}", ago: Localized.ago(at)))

  @doc "When it was used last and when it ends."
  @spec used(map()) :: Phoenix.LiveView.Rendered.t()
  def used(%{last_used_at: at} = key),
    do: two(if(at, do: Localized.ago(at), else: gettext("Not used yet")), ends_in(key))

  defp ends_in(%{ends_at: nil}), do: gettext("does not end")
  defp ends_in(%{live: false}), do: gettext("has ended")

  defp ends_in(%{ends_at: at}),
    do: gettext("ends {$day}", day: at |> DateTime.to_date() |> Localized.date())

  defp two(first, second) do
    assigns = %{__changed__: nil, first: first, second: second}

    ~H"""
    <span class="block min-w-0">
      <bdi class="block truncate text-xs font-semibold text-[#3a382f]">{@first}</bdi>
      <span class="block text-[11px] font-medium text-[#6f6d68]">{@second}</span>
    </span>
    """
  end

  @doc "Whether nobody used the key for a month although it is older than that."
  @spec stale?(map()) :: boolean()
  def stale?(%{last_used_at: used, inserted_at: made}),
    do: DateTime.diff(DateTime.utc_now(), used || made) > @month * @day

  @doc "The rights as the choices of the form: those the person who makes the key holds themselves."
  @spec choices(map()) :: [{String.t(), String.t()}]
  def choices(%{current_user: maker}),
    do: maker |> Rights.held(maker.site_id) |> Enum.map(&{Rights.label(&1), &1})

  @doc "When a key may end."
  @spec ends(map()) :: [{String.t(), String.t()}]
  def ends(_state) do
    [
      {gettext("In 30 days"), "30"},
      {gettext("In 90 days"), "90"},
      {gettext("In 1 year"), "365"},
      {gettext("It does not end"), ""}
    ]
  end

  @doc "The line over the button of the form."
  @spec once() :: String.t()
  def once do
    gettext(
      "The key is shown once, right after you make it. Commerce keeps only a fingerprint of it, so nobody can read it later, not even a master."
    )
  end

  @doc "The line under the words of an empty list."
  @spec empty() :: String.t()
  def empty do
    gettext(
      "Nothing outside the admin can read or change it. Make a key when an app, a till or a script has to."
    )
  end

  @doc "The button that reads older keys."
  @spec more() :: String.t()
  def more, do: gettext("Show more")
end
