# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Fragments.OfCustomer do
  @moduledoc """
  What every row about a customer has: its customer, of the same store by the database's own key, the
  store's own read (`:read`), and the read that a merge moves the rows of the other customer with
  (`:system_of_customer`). A row goes when its site goes.

  The customer is private: nobody's filter or sort reaches the customer's own fields through a row.
  """

  use Spark.Dsl.Fragment,
    of: Ash.Resource,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :customer, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
    end
  end

  actions do
    read :read do
      description "The store's rows."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :system_of_customer do
      description "Every row of one customer, for a merge."
      argument :customer_id, :uuid, allow_nil?: false
      filter expr(customer_id == ^arg(:customer_id))
    end
  end

  policies do
    policy action(:system_of_customer) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id
    create_timestamp :inserted_at, public?: true
  end

  relationships do
    belongs_to :customer, MishkaCommerce.Buyers.Customer do
      allow_nil? false
      attribute_public? true
    end
  end
end
