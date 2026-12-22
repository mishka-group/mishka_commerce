# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.CustomerNote do
  @moduledoc """
  A note the staff keeps on a customer, with who wrote it. No buyer reads one: there is no action for them.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.CustomerPolicies,
      MishkaCommerce.Buyers.Fragments.OfCustomer,
      MishkaCommerce.Buyers.Fragments.NoteList
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Buyers.Changes.{Happened, StillHere}
  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerce.Resources.Calculations.DoneBy

  postgres do
    table "mishka_commerce_customer_notes"

    references do
      reference :author, on_delete: :nilify
    end

    custom_indexes do
      index [:customer_id, :inserted_at]
    end
  end

  guardedstruct do
    auto_wire true
    field :text, :string, derives: "sanitize(trim)"
  end

  actions do
    read :of_customer do
      description "The notes on one customer, the newest first."
      argument :customer_id, :uuid, allow_nil?: false
      filter expr(customer_id == ^arg(:customer_id))
      prepare build(sort: [inserted_at: :desc, id: :desc], load: [:done_by])
    end

    create :create do
      description "Writes a note on a customer."
      primary? true
      accept [:customer_id, :text]
      validate {TenantContext, require_master: false}

      validate present(:text), message: dgettext_noop("errors", "is required")
      change relate_actor(:author, allow_nil?: true)
      change StillHere
      change {Happened, kind: :noted}
    end

    update :system_move do
      description "Hands the note to the customer who stays."
      accept [:customer_id]
    end

    destroy :destroy do
      description "Takes a note away, for good."
      primary? true
      require_atomic? false
      validate {TenantContext, require_master: false}
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "customers", "changed"], transform: &Helpers.of_customer/1
    publish_all :destroy, ["area", "customers", "changed"], transform: &Helpers.of_customer/1
  end

  policies do
    policy action(:system_move) do
      forbid_if always()
    end
  end

  attributes do
    attribute :text, :string do
      allow_nil? false
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 300
    end
  end

  relationships do
    belongs_to :author, User do
      domain MishkaCmsCore.Accounts
      attribute_public? true
    end
  end

  signals_in do
    from MishkaCommerce.Buyers.Signals do
      on :customer_merged, :system_move,
        read_action: :system_of_customer,
        args: [customer_id: :from_id],
        inputs: [customer_id: :to_id]
    end
  end

  calculations do
    calculate :done_by, :term, {DoneBy, of: :author_id} do
      description "Who of the staff did it, as far as the reader may know. Nobody for a buyer's own act and the system's."
    end
  end
end
