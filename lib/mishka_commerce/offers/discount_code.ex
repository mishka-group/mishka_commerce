# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.DiscountCode do
  @moduledoc """
  A code a buyer types for a discount (`MishkaCommerce.Offers.Discount`): the one the seller gave it, or one of
  the many made at once, which share a `batch` and are each for one order.

  A code is worth money, so it is `sensitive?`: no log, no error and no event has it, no filter or sort from outside asks
  about it, and only who holds `admin:dashboard:commerce:discount` reads it. A lookup compares the whole code
  (`code_is`).

  It is kept in capitals, and is one in its store. A deleted discount gives its codes back (`retired_at`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    fragments: [MishkaCommerce.Resources.Fragments.DiscountPolicies]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Offers.Discount

  postgres do
    table "mishka_commerce_discount_codes"
    repo Application.compile_env!(:mishka_cms_core, :repo)
    identity_wheres_to_sql one_in_store: "retired_at IS NULL"

    references do
      reference :site, on_delete: :delete
      reference :discount, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
    end

    check_constraints do
      check_constraint :uses_count, "discount_code_uses_count",
        check: ~s{uses_count BETWEEN 0 AND coalesce("limit", uses_count)},
        message: "is more than the code allows"
    end

    custom_indexes do
      index [:discount_id, :batch]
    end
  end

  actions do
    read :read do
      description "The store's codes."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :batch_of do
      description "The many codes of a discount, as they were made."
      argument :discount_id, :uuid, allow_nil?: false
      filter expr(discount_id == ^arg(:discount_id) and is_batch and is_nil(retired_at))
      prepare build(sort: [inserted_at: :asc, id: :asc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :system_make do
      description "Writes a code of a discount that is being saved."
      primary? true
      accept [:discount_id, :code, :batch, :limit]
    end

    update :system_retire do
      description "Gives the code back to the store, or takes it again."
      accept [:retired_at]
    end

    update :system_count do
      description "Adds a use or takes one away. `MishkaCommerce.Offers` asks for a row below its limit."
      accept []
      argument :by, :integer, allow_nil?: false, constraints: [min: -1, max: 1]
      change atomic_update(:uses_count, expr(uses_count + ^arg(:by)))
    end

    destroy :system_drop do
      description "Deletes a code no order used."
      primary? true
    end
  end

  policies do
    policy action([:system_make, :system_retire, :system_count, :system_drop]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :code, :string do
      allow_nil? false
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 40, match: ~r/\A[A-Z0-9]{2,20}(-[A-Z0-9]{10})?\z/
    end

    attribute :batch, :string do
      public? true
      constraints max_length: 10

      description "What the many codes of a discount start with. Nothing for the one a seller typed."
    end

    attribute :limit, :integer do
      public? true
      constraints min: 1
      description "How often this one code works: once for one of the many."
    end

    attribute :uses_count, :integer do
      allow_nil? false
      default 0
      writable? false
      public? true
      constraints min: 0
    end

    attribute :retired_at, :utc_datetime_usec
    create_timestamp :inserted_at, public?: true
  end

  relationships do
    belongs_to :discount, Discount, allow_nil?: false, attribute_public?: true
  end

  calculations do
    calculate :is_batch, :boolean, expr(not is_nil(batch))

    calculate :code_is, :boolean do
      argument :text, :string, allow_nil?: false
      calculation expr(code == ^arg(:text))
    end

    calculate :holds, :boolean do
      description "Whether `text`, in small letters, is in the code: the seller's own search."
      argument :text, :string, allow_nil?: false
      calculation expr(contains(string_downcase(code), ^arg(:text)))
    end
  end

  identities do
    identity :one_in_store, [:code] do
      where expr(is_nil(retired_at))
      message dgettext_noop("errors", "This code exists already.")
    end
  end
end
