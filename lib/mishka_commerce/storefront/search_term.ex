# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.SearchTerm do
  @moduledoc """
  What was searched in the shop on a day, how often, and how often something was found. It holds the words alone, in small
  letters: nobody who searched is in it, and what looks like an address of an email or a long number is never kept
  (`MishkaCommerce.Storefront.Tally`). A day is forgotten after ninety.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshOban],
    fragments: [
      MishkaCommerce.Storefront.Fragments.Counted,
      MishkaCommerce.Resources.Fragments.StorefrontPolicies
    ]

  require Ash.Query

  postgres do
    table "mishka_commerce_search_terms"

    custom_indexes do
      index [:day]
    end
  end

  oban do
    triggers do
      trigger :forget do
        action :system_forget
        read_action :system_every
        use_tenant_from_record? true
        where expr(day < ago(90, :day))
        scheduler_cron "20 3 * * *"
        queue :commerce
        max_attempts 5
        scheduler_module_name MishkaCommerce.Storefront.SearchTerm.ForgetScheduler
        worker_module_name MishkaCommerce.Storefront.SearchTerm.ForgetWorker
      end
    end
  end

  actions do
    read :found_nothing do
      description "The words of the last thirty days no search found anything for, the most searched first."

      prepare fn query, _context ->
        query
        |> Ash.Query.filter(found == 0 and day >= ago(30, :day))
        |> Ash.Query.sort(count: :desc)
      end
    end

    create :system_count do
      description "Adds what one node counted of a day."
      accept [:term, :day, :count, :found]
      upsert? true
      upsert_identity :one_a_day
      upsert_fields []
      change atomic_update(:count, expr(count + upsert_conflict(:count)))
      change atomic_update(:found, expr(found + upsert_conflict(:found)))
    end
  end

  attributes do
    attribute :term, :string do
      allow_nil? false
      public? true
      constraints max_length: 100
    end

    attribute :found, :integer do
      allow_nil? false
      default 0
      public? true
      description "How many of the searches found something."
    end
  end

  identities do
    identity :one_a_day, [:term, :day]
  end
end
