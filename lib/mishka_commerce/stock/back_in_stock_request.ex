# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.BackInStockRequest do
  @moduledoc """
  A buyer who wants to be told when a sold out variant is back: an address, the language to write in and
  whether its owner said yes. It is for live products that say so (`sold_out_way: :tell_me`), while sold out.

      asked ──confirm──▶ waiting ──back in stock──▶ told ──confirm──▶ waiting

  ## Anyone can type any address

  So an address that was only typed is `asked` and nothing more: it is not told, not counted for the seller,
  and has no consent. `commerce:stock:confirm_buyer` asks for one email to it, whose link carries the `key`;
  `:public_confirm` with that key makes the row `waiting` and writes down when they agreed. A signed-in buyer
  who asks for their own confirmed address has proved it already and waits at once.

  Asking again for an address that is known changes nothing of its row but when it was last written to. A
  stop is not kept here but with the address (`MishkaCommerce.Store.Mailbox`), as a request goes with its
  variant: for an address that is stopped nothing is stored and nobody is written to.

  ## What a visitor learns and how often they may ask

  `:public_ask` answers the same for an address it knows, one it does not and one it no longer writes to, and
  so does the other for a key nobody has. A visitor asks 10 times an hour, by the `commerce_visitor` of the
  action's context (`MishkaCommerce.Stock.Actions.BackInStock`); an address gets one such email a day for a variant and
  three a day in all.

  ## Told once

  When units can be sold again, the trigger `:tell_back_in_stock` turns the row from `waiting` to `told`,
  where it still waits, and after commit tells `commerce:stock:back_for_buyer` with the request's id and
  never the address. The area of the emails listens to both notices (lane 5.3) and reads whom to write to as
  the email leaves, with `MishkaCommerce.Stock.letter/2`, the one way to the address: it answers `:silent` when
  the owner stopped meanwhile. The request's id is its idempotency key.

  What was told is deleted 30 days later, what nobody confirmed after 7, and what a stop left at night
  (`:forget`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshOban],
    notifiers: [Ash.Notifier.PubSub],
    fragments: [MishkaCommerce.Resources.Fragments.StockPolicies]

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCmsCore.Accounts.Types.Email
  alias MishkaCommerce.Buyers.Calculations.InOtherLetters
  alias MishkaCommerce.Events
  alias MishkaCommerce.Resources.Changes.{LinkKey, Tell}
  alias MishkaCommerce.Resources.Types.Language
  alias MishkaCommerce.Stock.Actions.BackInStock
  alias MishkaCommerce.Stock.WaitingSignals

  postgres do
    table "mishka_commerce_back_in_stock_requests"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :shelf, ignore?: true
      reference :site, on_delete: :delete
      reference :variant, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
      reference :mailbox, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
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

        where expr(
                state == :waiting and is_nil(mailbox.stopped_at) and shelf.live and
                  shelf.to_sell > 0
              )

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
                  (state == :asked and asked_at < ago(7, :day)) or
                  not is_nil(mailbox.stopped_at)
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

      argument :email, Email,
        allow_nil?: false,
        sensitive?: true,
        constraints: [max_length: 160, match: ~r/\A[^\s@]+@[^\s@]+\.[^\s@]+\z/]

      argument :language, Language
      argument :consent, :boolean, allow_nil?: false, default: false
      run &BackInStock.ask/2
    end

    action :public_confirm do
      description "Says yes to the email, by the key of the link in it. A press, never a mere visit."
      argument :key, :string, allow_nil?: false, sensitive?: true, constraints: [max_length: 80]
      run &BackInStock.confirm/2
    end

    create :system_ask do
      description "Keeps an address somebody typed, and asks for the email that confirms it."
      primary? true
      accept [:variant_id, :mailbox_id, :email, :language]
      upsert? true
      upsert_identity :one_a_buyer
      upsert_fields [:asked_at]
      change LinkKey
      change set_attribute(:asked_at, &DateTime.utc_now/0)
      emit WaitingSignals, :buyer_asked, fields: [request_id: :id, at: :asked_at]
      change {Tell, notice: Events.stock_confirm_buyer(), payload: &__MODULE__.to_write/1}
    end

    create :system_wait do
      description "The owner of the address, signed in, waits."
      accept [:variant_id, :mailbox_id, :email, :language]
      upsert? true
      upsert_identity :one_a_buyer
      upsert_fields [:state, :consented_at]
      change LinkKey
      change set_attribute(:state, :waiting)
      change set_attribute(:consented_at, &DateTime.utc_now/0)
    end

    update :system_confirm do
      description "The owner of the address agreed."
      change filter(expr(state != :waiting))
      change set_attribute(:state, :waiting)
      change atomic_update(:consented_at, expr(now()))
    end

    update :system_tell do
      description "Says the variant is back, once."
      require_atomic? false
      change filter(expr(state == :waiting and is_nil(mailbox.stopped_at)))
      change set_attribute(:state, :told)
      change set_attribute(:told_at, &DateTime.utc_now/0)
      emit WaitingSignals, :buyer_waited, fields: [request_id: :id, at: :told_at]
      change {Tell, notice: Events.stock_back_for_buyer(), payload: &__MODULE__.to_write/1}
    end

    update :system_respell do
      description "Writes the email as it is kept now, for a request from before (`MishkaCommerce.Buyers.Spellings`)."
      accept [:email]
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

    policy action([:public_ask, :public_confirm]) do
      authorize_if always()
    end

    policy action([
             :system_waiting,
             :system_respell,
             :system_ask,
             :system_wait,
             :system_confirm,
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
    attribute :email, Email, allow_nil?: false, sensitive?: true

    attribute :language, Language, public?: true

    attribute :state, :atom do
      allow_nil? false
      default :asked
      public? true
      constraints one_of: [:asked, :waiting, :told]
    end

    attribute :key, :string do
      allow_nil? false
      sensitive? true
      writable? false
      description "What the link that confirms it carries. One for as long as the row is there."
    end

    attribute :asked_at, :utc_datetime_usec do
      allow_nil? false
      default &DateTime.utc_now/0
      public? true
      description "When somebody last asked and the address was to be written to."
    end

    attribute :consented_at, :utc_datetime_usec do
      public? true
      description "When the owner of the address agreed. Nothing while nobody proved to be."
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

    belongs_to :mailbox, MishkaCommerce.Store.Mailbox, allow_nil?: false

    belongs_to :shelf, MishkaCommerce.Stock.Shelf do
      source_attribute :variant_id
      define_attribute? false
    end
  end

  calculations do
    calculate :in_other_letters, :boolean, InOtherLetters do
      description "Whether its email has letters beside a to z."
    end
  end

  identities do
    identity :one_a_buyer, [:variant_id, :mailbox_id]
    identity :one_a_key, [:key]
  end

  @doc "What the plugins are told of a buyer who is to be written to: never the address."
  @spec to_write(struct()) :: %{request_id: String.t(), variant_id: String.t()}
  def to_write(%{id: id, variant_id: variant_id}), do: %{request_id: id, variant_id: variant_id}
end
