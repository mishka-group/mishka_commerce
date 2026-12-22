# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.BackInStockRequest do
  @moduledoc """
  A visitor who asked to be told when a sold out variant is back: an address, the language to write in,
  and when they agreed. It is for live products that say so (`sold_out_way: :tell_me`), while sold out.

  ## A visitor's two actions

  `:public_ask` answers the same whether the address had asked before or not, and refuses without
  `consent`. `:public_stop` takes the `key` of the link every email carries and deletes the row; it answers
  the same for a key nobody has. The caller limits how often one visitor asks
  (`MishkaCmsCore.Runtime.States.RateLimitState`).

  ## Told once

  When units can be sold again, the trigger `:tell_back_in_stock` turns the row from `waiting` to `told`,
  where it still waits, and after commit tells `commerce:stock:back_for_buyer` with the request's id and
  never the address. The area of the emails listens and writes (lane 5.3), with the id as its
  idempotency key. A row that was told is deleted 30 days later (`:forget`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshOban],
    notifiers: [Ash.Notifier.PubSub, MishkaCommerce.Stock.Notifiers.Tell],
    fragments: [MishkaCommerce.Resources.Fragments.StockPolicies]

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCommerce.Stock.Changes.StopKey
  alias MishkaCommerce.Stock.Helpers.Ask

  postgres do
    table "mishka_commerce_back_in_stock_requests"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :shelf, ignore?: true
      reference :site, on_delete: :delete
      reference :variant, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
    end

    custom_indexes do
      index [:variant_id], where: "state = 'waiting'", name: "mishka_commerce_requests_waiting"
      index [:told_at], where: "state = 'told'", all_tenants?: true
    end
  end

  oban do
    triggers do
      trigger :tell_back_in_stock do
        action :system_tell
        read_action :system_waiting
        use_tenant_from_record? true
        where expr(state == :waiting and shelf.live and shelf.to_sell > 0)
        scheduler_cron "* * * * *"
        queue :commerce
        max_attempts 5
        scheduler_module_name MishkaCommerce.Stock.BackInStockRequest.TellScheduler
        worker_module_name MishkaCommerce.Stock.BackInStockRequest.TellWorker
      end

      trigger :forget do
        action :system_forget
        read_action :system_waiting
        use_tenant_from_record? true
        where expr(state == :told and told_at < ago(30, :day))
        scheduler_cron "40 3 * * *"
        queue :commerce
        max_attempts 5
        scheduler_module_name MishkaCommerce.Stock.BackInStockRequest.ForgetScheduler
        worker_module_name MishkaCommerce.Stock.BackInStockRequest.ForgetWorker
      end
    end
  end

  actions do
    read :read do
      description "The store's requests."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :system_waiting do
      description "The requests of every store, for the jobs."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    action :public_ask do
      description "Asks to be told when a variant is back."
      argument :variant_id, :uuid, allow_nil?: false

      argument :email, :ci_string,
        allow_nil?: false,
        sensitive?: true,
        constraints: [max_length: 160, match: ~r/\A[^\s@]+@[^\s@]+\.[^\s@]+\z/]

      argument :language, :string, constraints: [max_length: 20]
      argument :consent, :boolean, allow_nil?: false, default: false
      run &Ask.ask/2
    end

    action :public_stop do
      description "Takes back what was asked, by the key of the link in the email."
      argument :key, :string, allow_nil?: false, sensitive?: true, constraints: [max_length: 80]
      run &Ask.stop/2
    end

    create :system_write do
      description "Keeps what a visitor asked, once an address and variant."
      primary? true
      accept [:variant_id, :email, :language]
      upsert? true
      upsert_identity :one_a_buyer
      upsert_fields [:language, :state, :told_at, :consented_at, :stop_key, :updated_at]
      change set_attribute(:state, :waiting)
      change set_attribute(:consented_at, &DateTime.utc_now/0)
      change StopKey
    end

    update :system_tell do
      description "Says the variant is back, once."
      require_atomic? false
      change filter(expr(state == :waiting))
      change set_attribute(:state, :told)
      change set_attribute(:told_at, &DateTime.utc_now/0)
    end

    destroy :system_forget do
      description "Deletes a request that is over."
      primary? true
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([:public_ask, :public_stop]) do
      authorize_if always()
    end

    policy action([:system_waiting, :system_write, :system_tell, :system_forget]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "stock", "changed"]
    publish_all :update, ["area", "stock", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :email, :ci_string, allow_nil?: false, sensitive?: true

    attribute :language, :string do
      public? true
      constraints max_length: 20
    end

    attribute :state, :atom do
      allow_nil? false
      default :waiting
      public? true
      constraints one_of: [:waiting, :told]
    end

    attribute :stop_key, :string do
      allow_nil? false
      sensitive? true
      writable? false
      description "What the link that stops it carries."
    end

    attribute :consented_at, :utc_datetime_usec, allow_nil?: false, public?: true
    attribute :told_at, :utc_datetime_usec, public?: true

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    belongs_to :variant, MishkaCommerce.Catalogue.Variant do
      allow_nil? false
      attribute_public? true
    end

    belongs_to :shelf, MishkaCommerce.Stock.Shelf do
      source_attribute :variant_id
      define_attribute? false
    end
  end

  identities do
    identity :one_a_buyer, [:variant_id, :email]
    identity :one_stop_key, [:stop_key]
  end
end
