# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.StockChanges do
  @moduledoc """
  The last changes of the stock of one variant, read when its drawer opens, by who may read them
  (`MishkaCommerce.Stock.StockMove`). Without the permission of the stock it says so.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Components

  @most 5

  @impl true
  def update(%{variant: variant, current_user: user} = assigns, socket) do
    opts = [
      tenant: variant.site_id,
      actor: user,
      page: [limit: @most],
      load: [:location, variant: [:id]]
    ]

    moves =
      case MishkaCommerce.list_stock_moves(%{variant_id: variant.id}, opts) do
        {:ok, %{results: moves}} -> moves
        {:error, %Ash.Error.Forbidden{}} -> :closed
      end

    new_socket = socket |> assign(assigns) |> assign(:moves, moves)
    {:ok, new_socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div data-testid="commerce-variant-changes">
      <p :if={@moves == :closed} class="m-0 text-xs font-medium text-[#6f6d68]">
        {gettext("Who keeps the stock sees them.")}
      </p>
      <p :if={@moves == []} class="m-0 text-xs font-medium text-[#6f6d68]">
        {gettext("Nothing changed its stock yet.")}
      </p>
      <Components.timeline
        :if={is_list(@moves) and @moves != []}
        entries={Enum.map(@moves, &entry/1)}
      />
    </div>
    """
  end

  defp entry(move) do
    %{
      title: "#{signed(move.quantity)} · #{kind(move.kind)}",
      icon: if(move.quantity < 0, do: "upload", else: "download"),
      tone: if(move.quantity < 0, do: :warn, else: :ok),
      note: Bidi.dotted([move.location.name, move.note]),
      at: Localized.ago(move.inserted_at)
    }
  end

  defp signed(units) when units > 0, do: "+" <> Localized.number(units)
  defp signed(units), do: Localized.number(units)

  defp kind(:start), do: gettext("counted at the start")
  defp kind(:received), do: gettext("came in")
  defp kind(:counted), do: gettext("shelf counted")
  defp kind(:damaged), do: gettext("damaged or lost")
  defp kind(:gift), do: gettext("given away")
  defp kind(:correction), do: gettext("corrected")
  defp kind(:sold), do: gettext("sent to a buyer")
  defp kind(:returned), do: gettext("came back")
  defp kind(moved) when moved in [:moved_in, :moved_out], do: gettext("moved between places")
end
