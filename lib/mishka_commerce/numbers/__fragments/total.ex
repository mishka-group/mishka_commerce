# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Fragments.Total do
  @moduledoc """
  What a total is, whatever time it is of: one row for a currency, moved by the orders alone (`MishkaCommerce.Numbers.Actions.Move`)
  and written again by the night (`MishkaCommerce.Numbers.Rebuilding`). Read by who may see the orders.
  """

  use Spark.Dsl.Fragment,
    of: Ash.Resource,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias MishkaCommerce.Amount

  postgres do
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  actions do
    read :read do
      description "The store's totals."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    destroy :system_forget do
      description "Forgets one."
      primary? true
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action([:system_forget, :system_add, :system_write]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :currency, :string,
      allow_nil?: false,
      public?: true,
      constraints: [min_length: 3, max_length: 3]

    attribute :placed, :integer do
      allow_nil? false
      default 0
      public? true
      description "The orders that were placed, paid or not."
    end

    attribute :orders, :integer do
      allow_nil? false
      default 0
      public? true

      description "Those that were sold: the store had money of them, and not all of it went back."
    end

    attribute :sales, Amount do
      allow_nil? false
      public? true
      description "What buyers paid, less what went back to them, each at the moment it moved."
    end
  end
end
