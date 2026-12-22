# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Notifiers.Tell do
  @moduledoc """
  Tells the plugins what happened to the stock (`MishkaCommerce.Stock.Signals`). It is a notifier, so it
  hears a change once the outermost transaction is through: a sale that is rolled back tells nothing.
  """

  use Ash.Notifier

  alias Ash.Notifier.Notification
  alias Ash.Resource
  alias MishkaCommerce.{Events, PluginRun}
  alias MishkaCommerce.Stock.{BackInStockRequest, StockMark, StockMove}

  @impl true
  def notify(%Notification{resource: StockMove, data: move}),
    do: PluginRun.tell(Events.stock_moved(), %{move: move}, move.site_id)

  def notify(%Notification{resource: StockMark, data: mark}) do
    case Resource.get_metadata(mark, :crossed) do
      {event, product_id} when event in [:ran_low, :came_back] ->
        PluginRun.tell(
          event(event),
          %{variant_id: mark.variant_id, product_id: product_id, state: mark.state},
          mark.site_id
        )

      _nothing_to_tell ->
        :ok
    end
  end

  def notify(%Notification{
        resource: BackInStockRequest,
        action: %{name: action},
        data: request
      })
      when action in [:system_tell, :system_write_to] do
    PluginRun.tell(
      to_write(action),
      %{request_id: request.id, variant_id: request.variant_id},
      request.site_id
    )
  end

  def notify(_other), do: :ok

  defp to_write(:system_tell), do: Events.stock_back_for_buyer()
  defp to_write(:system_write_to), do: Events.stock_confirm_buyer()

  defp event(:ran_low), do: Events.stock_ran_low()
  defp event(:came_back), do: Events.stock_came_back()
end
