# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.DayTotal do
  @moduledoc """
  What a store sold on one day, in one currency. Every page reads its money numbers from these rows, through
  `MishkaCommerce.Numbers`, and each is moved in the transaction of the order that moves it (ADR 0011).

  The day is the store's own (`MishkaCommerce.Helpers.TimeZones`).

  | Column | What it counts | On the day |
  |---|---|---|
  | `placed` | orders placed, paid or not | they were placed |
  | `orders`, `units`, `total`, `items`, `discount`, `delivery_price`, `tax_total` | the orders sold, and what they came to | the store first had money of them |
  | `sales` | what buyers paid, less what went back | the money moved |
  | `refunds` | what went back | it went back |

  So a refund makes today's sales less and leaves those of the day of the order. An order whose money went back whole is not
  sold any more: it leaves the counts of its own day. A test order is in no number.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshOban],
    fragments: [
      MishkaCommerce.Numbers.Fragments.Total,
      MishkaCommerce.Resources.Fragments.OrderPolicies
    ]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Numbers.Actions.Move
  alias MishkaCommerce.Numbers.Changes.Adds
  alias MishkaCommerce.Numbers.Rebuilding

  @amounts [:sales, :refunds, :total, :items, :discount, :delivery_price, :tax_total]
  @adds [:placed, :orders, :units | @amounts]
  @sums [
    refunds: "What went back to the buyers.",
    total: "What the orders sold came to.",
    items: "Their lines, before the discount.",
    discount: "What was taken off.",
    delivery_price: "What their buyers paid for the delivery.",
    tax_total: "Their tax."
  ]

  postgres do
    table "mishka_commerce_day_totals"

    check_constraints do
      check_constraint :sales, "day_total_one_currency",
        check: Enum.map_join(@amounts, " AND ", &"(#{&1}).currency_code = currency"),
        message: "every amount of a day is of its currency"
    end
  end

  oban do
    scheduled_actions do
      schedule :rebuild, "20 2 * * *" do
        action :system_rebuild
        queue :commerce
        max_attempts 3
        worker_module_name __MODULE__.RebuildWorker
      end
    end
  end

  actions do
    action :system_move do
      description "An order was placed, paid, given back or changed: its day moves with it."
      argument :signal, :term, allow_nil?: false
      run Move
    end

    action :system_rebuild do
      description "Counts yesterday and today of every store again, and says what had drifted."
      run fn _input, _context -> Rebuilding.nightly() end
    end

    create :system_add do
      description "Adds to the day."
      accept [:day, :currency | @adds]
      upsert? true
      upsert_identity :one_a_day
      upsert_fields []
      change Adds
    end

    create :system_write do
      description "Writes the day as it was counted again."
      accept [:day, :currency | @adds]
      upsert? true
      upsert_identity :one_a_day
      upsert_fields @adds
    end
  end

  policies do
    policy action([:system_move, :system_rebuild]) do
      forbid_if always()
    end
  end

  attributes do
    attribute :day, :date, allow_nil?: false, public?: true

    attribute :units, :integer do
      allow_nil? false
      default 0
      public? true
      description "The things in the orders sold."
    end

    for {name, about} <- @sums do
      attribute name, Amount, allow_nil?: false, public?: true, description: about
    end
  end

  signals_in do
    from MishkaCommerce.Orders.Signals do
      on :order_placed, :when_placed, action: :system_move
      on :order_money, :when_paid, action: :system_move
      on :order_sold, :when_sold, action: :system_move
    end
  end

  identities do
    identity :one_a_day, [:day, :currency]
  end

  @doc "The columns that say which time a row is of."
  @spec at() :: [atom()]
  def at, do: [:day]

  @doc "The columns that are added up."
  @spec adds() :: [atom()]
  def adds, do: @adds
end
