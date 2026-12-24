# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Cart do
  @moduledoc """
  What a visitor of a store has picked, and how far they came with it. Every press of theirs is written here at once, so going back, a
  second tab and a lost connection find the cart as it was (`MishkaCommerce.Carts`).

  | `state` | means |
  |---|---|
  | `:open` | it is being filled or paid. A visitor and an account have one each |
  | `:ordered` | it is an order now, `cart_id` of `MishkaCommerce.Orders.Order` |
  | `:moved` | its lines went to the cart of the account its visitor signed in with |

  ## Whose it is

  A guest's is found by `visitor`, the hash of the key the CMS keeps in their session, and never the key (ADR 0002). An account's is found by
  `user_id`, so it is the same one on each of their devices. `was_visitor` is the hash of the guest who had it before they signed in: a page
  that was opened before that still holds the old key, and is told to load again.

  `stage` is the furthest step the buyer reached, for who asks why a cart was left.

  ## What a payment is opened with

  `version` is another one after every change of what it holds or where it goes. `attempt` counts the tries to pay it, and `asked` names
  what the last one was asked for, so the same press twice is the same try (`MishkaCommerce.Pay.checkout/2`).

  It has an email and an address in it, so it is in no log and no event, a visitor reads it only through `MishkaCommerce.Carts`, and the job
  `:forget` deletes one that nobody touched for thirty days.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshOban],
    fragments: [MishkaCommerce.Resources.Fragments.OrderPolicies]

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCmsCore.Accounts.User
  alias MishkaCommerce.Carts.CartLine
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Pay.Checkout

  @typed [:language, :stage, :email, :phone, :note, :agreed_to, :terms_at] ++
           [:ship_to, :delivery_key, :code, :code_id, :custom]

  postgres do
    table "mishka_commerce_carts"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    identity_wheres_to_sql one_a_visitor: "state = 'open' AND visitor IS NOT NULL",
                           one_an_account: "state = 'open' AND user_id IS NOT NULL"

    references do
      reference :site, on_delete: :delete
      reference :user, on_delete: :delete
    end

    custom_indexes do
      index [:was_visitor], where: "was_visitor IS NOT NULL"
      index [:updated_at], all_tenants?: true
    end
  end

  oban do
    triggers do
      trigger :forget do
        action :system_forget
        read_action :system_forgotten
        use_tenant_from_record? true
        where expr(updated_at < ago(30, :day))
        scheduler_cron "17 * * * *"
        queue :commerce
        max_attempts 3
        scheduler_module_name MishkaCommerce.Carts.Cart.ForgetScheduler
        worker_module_name MishkaCommerce.Carts.Cart.ForgetWorker
      end
    end
  end

  actions do
    read :read do
      description "The carts of the store."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :system_forgotten do
      description "The carts of every store nobody touched any more, for the job."
      multitenancy :allow_global
      pagination keyset?: true, required?: false
    end

    create :system_open do
      description "The open cart of a guest, made when there is none, and locked either way."
      accept [:visitor, :language]
      upsert? true
      upsert_identity :one_a_visitor
      upsert_fields [:updated_at]
    end

    create :system_open_account do
      description "The open cart of an account, made when there is none, and locked either way."
      accept [:user_id, :language]
      upsert? true
      upsert_identity :one_an_account
      upsert_fields [:updated_at]
    end

    update :system_write do
      description "Writes what a press changed, and names the cart anew."
      accept @typed
      change atomic_update(:version, expr(version + 1))
    end

    update :system_keep do
      description "Notes what changes nothing the buyer has to agree to: the tax that was counted, the try to pay, how far they came."
      accept [:tax, :attempt, :asked, :stage]
    end

    update :system_hand_over do
      description "Gives a guest's cart to the account they signed in with."
      accept [:user_id, :was_visitor]
      change set_attribute(:visitor, nil)
    end

    update :system_end do
      description "Ends it: it is an order, or its lines are in another cart."
      accept [:state, :visitor, :was_visitor]
      change atomic_update(:version, expr(version + 1))
    end

    destroy :system_forget do
      description "Deletes a cart with the email and the address in it."
      primary? true
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([
             :system_forgotten,
             :system_open,
             :system_open_account,
             :system_write,
             :system_keep,
             :system_hand_over,
             :system_end,
             :system_forget
           ]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :state, :atom do
      allow_nil? false
      public? true
      default :open
      constraints one_of: [:open, :ordered, :moved]
    end

    attribute :stage, :atom do
      allow_nil? false
      public? true
      default :cart
      constraints one_of: [:cart, :contact, :delivery, :payment]
    end

    attribute :visitor, :string, sensitive?: true, constraints: [max_length: 64]
    attribute :was_visitor, :string, sensitive?: true, constraints: [max_length: 64]
    attribute :language, :string, public?: true, constraints: [max_length: 20]
    attribute :email, :string, sensitive?: true, constraints: [max_length: 320]
    attribute :phone, :string, sensitive?: true, constraints: [max_length: 40]
    attribute :note, :string, sensitive?: true, constraints: [max_length: 1_000]

    attribute :agreed_to, :string do
      constraints max_length: 500
      description "The words of the news the buyer said yes to, as they read them. Nil for a no."
    end

    attribute :terms_at, :utc_datetime_usec, description: "When the buyer accepted the terms."

    attribute :ship_to, :map do
      sensitive? true
      description "`MishkaCommerce.Carts.Snapshot.Place` as far as it is written."
    end

    attribute :delivery_key, :string, public?: true, constraints: [max_length: 130]
    attribute :code, :string, public?: true, constraints: [max_length: 100]
    attribute :code_id, :uuid, description: "The code once it was found to be one."

    attribute :tax, :map do
      sensitive? true
      description "The last answer of the tax service (`MishkaCommerce.Pay.TaxAnswer`)."
    end

    attribute :version, :integer, allow_nil?: false, public?: true, default: 1
    attribute :attempt, :integer, allow_nil?: false, public?: true, default: 0
    attribute :asked, :string, constraints: [max_length: 100]

    attribute :custom, :map do
      allow_nil? false
      public? true
      default %{}
      description "A plugin's own, copied to the order."
    end

    timestamps(public?: true, type: :utc_datetime_usec)
  end

  relationships do
    belongs_to :user, User, domain: MishkaCmsCore.Accounts

    has_many :lines, CartLine do
      sort [:inserted_at, :id]
    end

    has_one :order, Order do
      destination_attribute :cart_id
    end

    has_many :attempts, Checkout do
      destination_attribute :cart_id
      filter expr(is_nil(for_order_id))
    end
  end

  calculations do
    calculate :done?, :boolean do
      description "Whether it is an order, or its money is on its way: nothing is put in it any more."

      calculation expr(
                    exists(order, true) or exists(attempts, state in [:waiting, :held, :settled])
                  )
    end
  end

  identities do
    identity :one_a_visitor, [:visitor] do
      where expr(state == :open and not is_nil(visitor))
    end

    identity :one_an_account, [:user_id] do
      where expr(state == :open and not is_nil(user_id))
    end
  end
end
