# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Domain do
  @moduledoc """
  The stock's part of the domain (`MishkaCommerce`): what a person does to it. What a cart, an order, a
  shipment and a return do is in `MishkaCommerce.Stock`.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Stock.Location do
      define :list_places, action: :places
      define :add_place, action: :create
      define :update_place, action: :update
      define :remove_place, action: :remove
      define :bring_place_back, action: :bring_back
    end

    resource MishkaCommerce.Stock.Shelf do
      define :list_stock, action: :list
      define :get_stock, action: :list, get_by: [:id]
      define :change_stock, action: :change_stock
      define :move_stock, action: :move_stock, args: [:from_id, :to_id, :units]
      define :set_low_from, action: :set_low_from, args: [:low_from]
    end

    resource MishkaCommerce.Stock.LowFromForm
    resource MishkaCommerce.Stock.MoveForm
    resource MishkaCommerce.Stock.StockLevel

    resource MishkaCommerce.Stock.StockMove do
      define :list_stock_moves, action: :log
      define :undo_stock_move, action: :undo
    end

    resource MishkaCommerce.Stock.StockMark
    resource MishkaCommerce.Stock.Hold
    resource MishkaCommerce.Stock.HoldLine

    resource MishkaCommerce.Stock.Batch do
      define :list_batches, action: :on_the_way
      define :get_batch, action: :read, get_by: [:id]
      define :expect_batch, action: :create
      define :receive_batch, action: :receive
      define :undo_receive_batch, action: :undo_receive
      define :cancel_batch, action: :cancel
    end

    resource MishkaCommerce.Stock.BatchLine

    resource MishkaCommerce.Stock.BackInStockRequest do
      define :tell_me_when_back, action: :public_ask, args: [:variant_id, :email]
      define :confirm_telling_me, action: :public_confirm, args: [:key]
    end
  end
end
