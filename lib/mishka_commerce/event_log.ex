# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.EventLog do
  @moduledoc """
  What happened in the shop: one row for each write of a resource that names it in its `events` block
  (AshEvents), with who did it, when, and the attributes that changed. The CMS's Activity log finds it by
  itself and shows each row to whoever may read the resource it is about.

  A resource that holds a buyer's personal data never joins it, so an erase has no history to chase
  (ADR 0012).

  What a resource calls `sensitive? true` is in no row (`MishkaCommerce.Resources.Changes.EventSecrets`).

  `site_id` is copied onto the row as it is written (`MishkaCommerce.Resources.Changes.EventSite`),
  so a store's history is read through an index. The rows are a log, never replayed.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.EventLog]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Resources.Calculations.DoneBy
  alias MishkaCommerce.Resources.Changes.{EventSecrets, EventSite}
  alias MishkaCommerce.Resources.Checks.Master

  postgres do
    table "mishka_commerce_event_logs"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :actor, on_delete: :nilify
    end

    custom_indexes do
      index [:site_id, :occurred_at]
      index [:record_id, :occurred_at]
    end
  end

  event_log do
    clear_records_for_replay MishkaCommerce.Resources.Helpers.NoReplay
    advisory_lock_key_generator MishkaCommerce.Resources.Helpers.EventLock
    primary_key_type Ash.Type.UUIDv7
    record_id_type :uuid
    public_fields :all

    persist_actor_primary_key :actor_id, MishkaCmsCore.Accounts.User do
      allow_nil? true
      attribute_type :uuid
    end
  end

  actions do
    read :read do
      description "The events: a master every store's, an admin the store's own."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if {AccessPermissions,
                    permissions: ["admin:dashboard:commerce:*", "admin:api:commerce:*"]}
    end

    policy action_type(:read) do
      authorize_if Master
      authorize_if expr(site_id == ^actor(:site_id))
    end

    policy action_type([:create, :update, :destroy, :action]) do
      forbid_if always()
    end
  end

  pub_sub do
    module Application.compile_env!(:mishka_cms_core, :endpoint)
    prefix "event_log"

    publish :create, ["created"]
  end

  changes do
    change EventSite, on: [:create]
    change EventSecrets, on: [:create]
  end

  attributes do
    attribute :site_id, :uuid do
      public? true
      description "The store the event belongs to."
    end
  end

  relationships do
    belongs_to :actor, MishkaCmsCore.Accounts.User do
      read_action :related
      sortable? false
      attribute_writable? false
    end
  end

  calculations do
    calculate :done_by, :term, {DoneBy, of: :actor_id} do
      description "Who did it, as far as the reader may know. Nobody for the system."
    end
  end
end
