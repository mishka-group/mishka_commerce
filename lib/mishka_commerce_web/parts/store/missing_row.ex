# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.MissingRow do
  @moduledoc "The cells of \"Texts that are missing\" (`MishkaCommerce.Store.MissingText`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.{Components, Design}

  @doc "What lacks its words, as a link to where they are written."
  @spec name(map()) :: Phoenix.LiveView.Rendered.t()
  def name(%{name: name, path: path}) do
    assigns = %{__changed__: nil, name: name, path: path}

    ~H"""
    <.link
      :if={@path}
      navigate={@path}
      class="block truncate text-[12.5px] font-bold text-[#17161a] no-underline hover:underline max-[640px]:py-3"
    >
      {@name}
    </.link>
    <span :if={!@path} class="block truncate text-[12.5px] font-bold text-[#17161a]">{@name}</span>
    """
  end

  @doc "How far it is."
  @spec state(:not_started | :partly) :: Phoenix.LiveView.Rendered.t()
  def state(state) do
    assigns = %{__changed__: nil, pill: pill(state)}

    ~H"""
    <Components.pill entry={@pill} />
    """
  end

  defp pill(:not_started), do: Design.pill(:bad, gettext("Not started"))
  defp pill(:partly), do: Design.pill(:warn, gettext("Partly"))
end
