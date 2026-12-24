# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.Lane do
  @moduledoc """
  The lanes of the page Fulfilment in words (`MishkaCommerce.Delivery.ToSend`): the name and the look of each tile, and what an empty one says.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Delivery.ToSend

  @doc "The tiles of the page: To pick only where the store has a step of its own before Packed."
  @spec options(map()) :: [{String.t(), String.t()}]
  def options(state) do
    site_id = get_in(state, [Access.key(:current_user), Access.key(:site_id)])

    for lane <- ToSend.lanes(), lane != "pick" or ToSend.picks?(site_id), do: {label(lane), lane}
  end

  @doc "The name of a lane."
  @spec label(String.t()) :: String.t()
  def label("pick"), do: gettext("To pick")
  def label("pack"), do: gettext("To pack")
  def label("waits"), do: gettext("Packed")
  def label("road"), do: gettext("On its way")
  def label("there"), do: gettext("Delivered")
  def label("hold"), do: gettext("On hold")

  @doc "The look of the tile of a lane."
  @spec info(String.t()) :: map()
  def info("pick"), do: %{icon: "list", tone: :warn, note: gettext("next: take it off the shelf")}
  def info("pack"), do: %{icon: "box", tone: :warn, note: gettext("next: in a box")}
  def info("waits"), do: %{icon: "store", tone: :info, note: gettext("next: handed over")}
  def info("road"), do: %{icon: "truck", tone: :info, note: gettext("the couriers have them")}
  def info("there"), do: %{icon: "check", tone: :ok, note: gettext("in the last 30 days")}
  def info("hold"), do: %{icon: "pause", tone: :bad, note: gettext("nobody packs these")}
  def info(_every_one), do: %{}

  @doc "What a lane with nothing in it says."
  @spec nothing(map()) :: map()
  def nothing(%{filter_values: %{q: "" <> text}}) when text != "" do
    %{
      title: gettext("No order here has {$text} in it", text: text),
      text: gettext("Look in another step, or type less of it."),
      clear: gettext("Show all of them")
    }
  end

  def nothing(%{filter_values: values}) do
    {title, text} = empty(to_string(values[:lane] || "pack"))
    %{title: title, text: text, clear: nil}
  end

  defp empty("pick"), do: {gettext("Nothing to pick"), gettext("A paid order comes here first.")}

  defp empty("pack"),
    do: {gettext("Everything is packed"), gettext("The next paid order comes here by itself.")}

  defp empty("waits"),
    do:
      {gettext("No parcel waits"),
       gettext("A packed parcel stands here until it is handed over.")}

  defp empty("road"),
    do: {gettext("No parcel is on its way"), gettext("It is here from when the courier has it.")}

  defp empty("there"),
    do:
      {gettext("None arrived lately"),
       gettext("What the buyers got in the last 30 days is here.")}

  defp empty(_hold),
    do:
      {gettext("Nothing is on hold"),
       gettext("An order somebody holds is here, and nobody packs it.")}
end
