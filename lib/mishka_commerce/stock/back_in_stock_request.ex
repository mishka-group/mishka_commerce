# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.BackInStockRequest do
  @moduledoc """
  A buyer who wants to be told when a sold out variant is back: an address, the language to write in and
  whether its owner said yes. It is for live products that say so (`sold_out_way: :tell_me`), while sold out.

      asked ──confirm──▶ waiting ──back in stock──▶ told ──confirm──▶ waiting
        any ──stop──▶ stopped ──confirm──▶ waiting

  ## Anyone can type any address

  So an address that was only typed is `asked` and nothing more: it is not told, not counted for the seller,
  and has no consent. `commerce:stock:confirm_buyer` asks for one email to it, whose link carries the `key`;
  `:public_confirm` with that key makes the row `waiting` and writes down when they agreed. A signed-in buyer
  who asks for their own confirmed address has proved it already and waits at once.

  Asking again for an address that is known changes nothing of its row but when it was last written to:
  the key is one for good, a row that waits stays as it is, and one that was told or stopped is moved by its
  owner alone. After `:public_stop` no address of that owner in the store is written to, whoever types it, until
  the owner confirms one.

  ## What a visitor learns and how often they may ask

  `:public_ask` answers the same for an address it knows, one it does not and one it no longer writes to, and
  so do the other two for a key nobody has. A visitor asks 10 times an hour, by the `commerce_visitor` of the
  action's context (`MishkaCommerce.Stock.Helpers.Ask`); an address gets one such email a day for a variant and
  three a day in all.

  ## Told once

  When units can be sold again, the trigger `:tell_back_in_stock` turns the row from `waiting` to `told`,
  where it still waits, and after commit tells `commerce:stock:back_for_buyer` with the request's id and
  never the address. The area of the emails listens to both notices and writes (lane 5.3), with the id as its
  idempotency key. What was told is deleted 30 days later and what nobody confirmed after 7 (`:forget`). A
  stopped address is kept, which is how it stays stopped.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshOban],
    notifiers: [Ash.Notifier.PubSub, MishkaCommerce.Stock.Notifiers.Tell],
    fragments: [MishkaCommerce.Resources.Fragments.StockPolicies]

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCommerce.Stock.Changes.RequestKey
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

        where expr(
                (state == :told and told_at < ago(30, :day)) or
                  (state == :asked and asked_at < ago(7, :day))
              )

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

    action :public_confirm do
      description "Says yes to the email, by the key of the link in it. A press, never a mere visit."
      argument :key, :string, allow_nil?: false, sensitive?: true, constraints: [max_length: 80]
      run &Ask.confirm/2
    end

    action :public_stop do
      description "Says no to every such email of the store, by the key of the link in one."
      argument :key, :string, allow_nil?: false, sensitive?: true, constraints: [max_length: 80]
      run &Ask.stop/2
    end

    create :system_write do
      description "Keeps an address somebody typed. One that is there already is left as it is."
      primary? true
      accept [:variant_id, :email, :language]
      upsert? true
      upsert_identity :one_a_buyer
      upsert_fields [:updated_at]
      change RequestKey
    end

    update :system_write_to do
      description "Asks for the email that confirms the address."
      change filter(expr(state != :waiting and (is_nil(asked_at) or asked_at < ago(1, :day))))
      change atomic_update(:asked_at, expr(now()))
    end

    update :system_confirm do
      description "The owner of the address agreed."
      change filter(expr(state != :waiting))
      change set_attribute(:state, :waiting)
      change atomic_update(:consented_at, expr(now()))
      change atomic_update(:decided_at, expr(now()))
    end

    update :system_stop do
      description "The owner of the address wants no more of it."
      change set_attribute(:state, :stopped)
      change atomic_update(:decided_at, expr(now()))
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

    policy action([:public_ask, :public_confirm, :public_stop]) do
      authorize_if always()
    end

    policy action([
             :system_waiting,
             :system_write,
             :system_write_to,
             :system_confirm,
             :system_stop,
             :system_tell,
             :system_forget
           ]) do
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
      default :asked
      public? true
      constraints one_of: [:asked, :waiting, :told, :stopped]
    end

    attribute :key, :string do
      allow_nil? false
      sensitive? true
      writable? false
      description "What the links of its emails carry. One for as long as the row is there."
    end

    attribute :asked_at, :utc_datetime_usec do
      public? true
      description "When an email to confirm the address was last asked for."
    end

    attribute :consented_at, :utc_datetime_usec do
      public? true
      description "When the owner of the address agreed. Nothing while nobody proved to be."
    end

    attribute :decided_at, :utc_datetime_usec do
      public? true
      description "When the owner last confirmed or stopped."
    end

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
    identity :one_a_key, [:key]
  end
end
