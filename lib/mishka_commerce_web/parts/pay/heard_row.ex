# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Pay.HeardRow do
  @moduledoc "The cells of \"What the provider tells the store\" (`MishkaCommerce.Pay.HeardRow`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerceWeb.{Components, Design}

  @doc "What it was, in the provider's own word."
  @spec type(String.t()) :: Phoenix.LiveView.Rendered.t()
  def type(type) do
    assigns = %{__changed__: nil, type: type}

    ~H"""
    <span dir="ltr" class={["block truncate text-[11.5px] text-[#17161a]", Components.mono_font()]}>
      {@type}
    </span>
    """
  end

  @doc "The messages in the provider's name that were refused in one day, in one line."
  @spec refused(%{:count => pos_integer(), optional(atom()) => any()}) :: String.t()
  def refused(%{count: count}) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} message with a wrong signature}}\n* {{{$count} messages with a wrong signature}}",
      count: count
    )
  end

  @doc "What became of it."
  @spec state(atom()) :: Phoenix.LiveView.Rendered.t()
  def state(state) do
    assigns = %{__changed__: nil, pill: pill(state)}

    ~H"""
    <Components.pill entry={@pill} />
    """
  end

  defp pill(:processed), do: Design.pill(:ok, gettext("Done"))
  defp pill(:pending), do: Design.pill(:info, gettext("Being worked"))
  defp pill(:failed), do: Design.pill(:bad, gettext("Did not work"))
  defp pill(:refused), do: Design.pill(:warn, gettext("Not believed"))
  defp pill(_skipped), do: Design.pill(:mute, gettext("Left out"))

  @doc "How long ago it came."
  @spec at(DateTime.t()) :: String.t()
  def at(at), do: Localized.ago(at)
end
