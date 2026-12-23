# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.VisitDay do
  @moduledoc """
  How many pages of the shop were seen on a day: of which kind, in which language and in which currency. It is all the shop
  knows of a visit. No visitor, no address of a computer and no cookie is behind it, so a page seen twice counts twice.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Storefront.Fragments.Counted,
      MishkaCommerce.Resources.Fragments.StorefrontPolicies
    ]

  require Ash.Query

  postgres do
    table "mishka_commerce_visit_days"
  end

  actions do
    action :seen, :integer do
      description "How many pages of the shop were seen in the last thirty days."

      run fn input, %{tenant: tenant} = context ->
        __MODULE__
        |> Ash.Query.filter(day >= ago(30, :day))
        |> Ash.sum(:count, Ash.Context.to_opts(context))
        |> then(fn result -> with {:ok, sum} <- result, do: {:ok, sum || 0} end)
      end
    end

    create :system_count do
      description "Adds what one node counted of a day."
      accept [:kind, :language, :currency, :day, :count]
      upsert? true
      upsert_identity :one_a_day
      upsert_fields []
      change atomic_update(:count, expr(count + upsert_conflict(:count)))
    end
  end

  attributes do
    attribute :kind, :string do
      allow_nil? false
      public? true
      description "The page: `shop`, `product`, `collection` or `search`."
      constraints max_length: 40
    end

    attribute :language, :string, allow_nil?: false, public?: true, constraints: [max_length: 35]
    attribute :currency, :string, allow_nil?: false, public?: true, constraints: [max_length: 3]
  end

  identities do
    identity :one_a_day, [:day, :kind, :language, :currency]
  end
end
