# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.HourTotal do
  @moduledoc """
  What a store sold in one hour, in one currency: today hour by hour, the same hour a week ago, and when in the week buyers
  order. It moves with the day (`MishkaCommerce.Numbers.DayTotal`, whose table says what each number counts) and is forgotten
  after five weeks.

  `day` and `clock` are what the calendar and the clock of the store showed: 14 is from two to three in the afternoon.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshOban],
    fragments: [
      MishkaCommerce.Numbers.Fragments.Total,
      MishkaCommerce.Resources.Fragments.OrderPolicies
    ]

  alias MishkaCommerce.Numbers.Changes.Adds

  @adds [:placed, :orders, :sales]

  postgres do
    table "mishka_commerce_hour_totals"

    custom_indexes do
      index [:day], all_tenants?: true
    end

    check_constraints do
      check_constraint :sales, "hour_total_one_currency",
        check: "(sales).currency_code = currency",
        message: "the amount of an hour is of its currency"
    end
  end

  oban do
    triggers do
      trigger :forget do
        action :system_forget
        read_action :system_every
        use_tenant_from_record? true
        where expr(day < ago(36, :day))
        scheduler_cron "50 3 * * *"
        queue :commerce
        max_attempts 5
        scheduler_module_name MishkaCommerce.Numbers.HourTotal.ForgetScheduler
        worker_module_name MishkaCommerce.Numbers.HourTotal.ForgetWorker
      end
    end
  end

  actions do
    read :system_every do
      description "The hours of every store, for the job that forgets the old ones."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    create :system_add do
      description "Adds to the hour."
      accept [:day, :clock, :currency | @adds]
      upsert? true
      upsert_identity :one_an_hour
      upsert_fields []
      change Adds
    end

    create :system_write do
      description "Writes the hour as it was counted again."
      accept [:day, :clock, :currency | @adds]
      upsert? true
      upsert_identity :one_an_hour
      upsert_fields @adds
    end
  end

  policies do
    policy action(:system_every) do
      forbid_if always()
    end
  end

  attributes do
    attribute :day, :date, allow_nil?: false, public?: true

    attribute :clock, :integer,
      allow_nil?: false,
      public?: true,
      constraints: [min: 0, max: 23]
  end

  identities do
    identity :one_an_hour, [:day, :clock, :currency]
  end

  @doc "The columns that say which time a row is of."
  @spec at() :: [atom()]
  def at, do: [:day, :clock]

  @doc "The columns that are added up."
  @spec adds() :: [atom()]
  def adds, do: @adds
end
