# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Signals do
  @moduledoc """
  What an order tells the other resources of Commerce, inside the same transaction: the day totals of the numbers, what a
  product sold. Whoever asks another service hears the notices after the commit instead (`commerce:order:placed` and those beside
  it in `MishkaCommerce.Events`). The emails hear the signals through a job each, written in the same transaction
  (`MishkaCommerce.Mail.Letter`), so none is lost when a node stops.

      signals_in do
        from MishkaCommerce.Orders.Signals do
          on :order_placed, :system_add, where: ..., inputs: [...]
        end
      end

  Every signal has the `test` of its order, and nothing that counts may listen to one of a test order. A signal that fails
  takes the order's own write back with it, so a listener does no more than write its rows.
  """

  use Ash.Signals

  signals do
    signal :order_placed do
      argument :order_id, :uuid, allow_nil?: false
      argument :customer_id, :uuid
      argument :test, :boolean, allow_nil?: false
      argument :currency, :string, allow_nil?: false
      argument :total_minor, :integer, allow_nil?: false
      argument :at, :utc_datetime_usec, allow_nil?: false
    end

    signal :order_money do
      argument :order_id, :uuid, allow_nil?: false
      argument :test, :boolean, allow_nil?: false
      argument :currency, :string, allow_nil?: false
      argument :paid_minor, :integer, allow_nil?: false
      argument :refunded_minor, :integer, allow_nil?: false
      argument :more_paid_minor, :integer, allow_nil?: false
      argument :more_refunded_minor, :integer, allow_nil?: false
      argument :at, :utc_datetime_usec, allow_nil?: false
    end

    signal :order_moved do
      argument :order_id, :uuid, allow_nil?: false
      argument :test, :boolean, allow_nil?: false
      argument :from, :string, allow_nil?: false
      argument :to, :string, allow_nil?: false
      argument :at, :utc_datetime_usec, allow_nil?: false
    end

    signal :order_changed do
      argument :order_id, :uuid, allow_nil?: false
      argument :test, :boolean, allow_nil?: false
      argument :version, :integer, allow_nil?: false
    end

    signal :order_ended do
      argument :order_id, :uuid, allow_nil?: false
      argument :test, :boolean, allow_nil?: false
      argument :at, :utc_datetime_usec, allow_nil?: false
    end
  end
end
