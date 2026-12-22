# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.SegmentMember do
  @moduledoc """
  That a customer is in a segment, and since when: written by `MishkaCommerce.Buyers.Segments.refresh/1`
  alone. What decides anything, such as a discount, asks the segment itself and not this.

  A merge takes the row of the customer who gave way out without a word; the next refresh says whether the one who stayed fits.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Resources.Fragments.CustomerPolicies,
      MishkaCommerce.Buyers.Fragments.OfCustomer,
      MishkaCommerce.Buyers.Fragments.MemberList
    ]

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Buyers.{Segment, Signals}

  @shown [customer: [:takes_emails, :city, :country, :is_erased]]

  postgres do
    table "mishka_commerce_segment_members"

    references do
      reference :segment, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
    end

    custom_indexes do
      index [:customer_id]
    end
  end

  actions do
    read :listed do
      description "Who is in the store's segments, with what a list shows of them."
      pagination offset?: true, keyset?: true, required?: false, countable: true
      prepare build(load: @shown)
    end

    read :master_listed do
      description "The same of every store, for a master."
      multitenancy :bypass
      pagination offset?: true, keyset?: true, required?: false, countable: true
      validate {TenantContext, require_master: true}
      prepare build(load: @shown)
    end

    create :system_join do
      primary? true
      accept [:segment_id, :customer_id]
      upsert? true
      upsert_identity :one_of_each
      upsert_fields []
    end

    destroy :system_leave do
      primary? true
      require_atomic? false
    end
  end

  policies do
    policy action([:system_join, :system_leave]) do
      forbid_if always()
    end
  end

  relationships do
    belongs_to :segment, Segment, allow_nil?: false, attribute_public?: true
  end

  signals_in do
    from Signals do
      on :customer_merged, :system_leave,
        read_action: :system_of_customer,
        args: [customer_id: :from_id]
    end
  end

  identities do
    identity :one_of_each, [:segment_id, :customer_id]
  end
end
