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

  ## Left

  A cart nobody pressed in for a while is left (`left_at`, the last press), and the job `:leave` notes what it was worth, whose it is and whether they may be
  written to. The next press of the buyer takes that back. `remind_at` is when the job `:remind` looks at it (`MishkaCommerce.Carts.Recovery`), and
  `won_at` when it became an order after a reminder (`MishkaCommerce.Carts.WonBack`). One that was filled by the link of another
  (`from_cart_id`) is never left itself: it is the same cart on another device.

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
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshOban],
    fragments: [
      MishkaCommerce.Carts.Fragments.LeftList,
      MishkaCommerce.Resources.Fragments.OrderPolicies
    ]

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerce.Carts.{CartLine, CartReminder}
  alias MishkaCommerce.Carts.Changes.{Leave, Remind}
  alias MishkaCommerce.Events
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Pay.Checkout
  alias MishkaCommerce.Resources.Changes.Tell

  @typed [:language, :stage, :email, :phone, :note, :agreed_to, :terms_at] ++
           [:ship_to, :delivery_key, :code, :code_id, :custom, :from_cart_id]

  postgres do
    table "mishka_commerce_carts"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    identity_wheres_to_sql one_a_visitor: "state = 'open' AND visitor IS NOT NULL",
                           one_an_account: "state = 'open' AND user_id IS NOT NULL"

    references do
      reference :site, on_delete: :delete
      reference :user, on_delete: :delete
      reference :from_cart, on_delete: :nilify
    end

    custom_indexes do
      index [:was_visitor], where: "was_visitor IS NOT NULL"
      index [:updated_at], all_tenants?: true
      index [:site_id, :left_at], where: "left_at IS NOT NULL"
      index [:remind_at], where: "remind_at IS NOT NULL", all_tenants?: true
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

      trigger :leave do
        action :system_leave
        read_action :system_every
        use_tenant_from_record? true

        where expr(
                state == :open and is_nil(left_at) and is_nil(from_cart_id) and
                  updated_at < ago(15, :minute) and exists(lines, true) and not done?
              )

        scheduler_cron "*/5 * * * *"
        queue :commerce
        max_attempts 3
        scheduler_module_name MishkaCommerce.Carts.Cart.LeaveScheduler
        worker_module_name MishkaCommerce.Carts.Cart.LeaveWorker
      end

      trigger :remind do
        action :system_remind
        read_action :system_every
        use_tenant_from_record? true
        lock_for_update? false
        where expr(state == :open and not is_nil(left_at) and remind_at <= now())
        scheduler_cron "*/5 * * * *"
        queue :commerce
        max_attempts 5
        scheduler_module_name MishkaCommerce.Carts.Cart.RemindScheduler
        worker_module_name MishkaCommerce.Carts.Cart.RemindWorker
      end
    end
  end

  actions do
    read :read do
      description "The carts of the store."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :left do
      description "The store's carts whose buyer went away, and those that came back as an order."
      filter expr(listed?)
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :master_left do
      description "The same of every store, for a master."
      filter expr(listed?)
      multitenancy :bypass
      pagination offset?: true, keyset?: true, required?: false, countable: true
      validate {TenantContext, require_master: true}
    end

    read :system_forgotten do
      description "The carts of every store nobody touched any more, for the job."
      multitenancy :allow_global
      pagination keyset?: true, required?: false
    end

    read :system_every do
      description "The carts of every store, for the jobs."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    update :system_leave do
      description "Notes that the buyer went away."
      require_atomic? false
      change filter(expr(state == :open and is_nil(left_at)))
      change Leave
      change {Tell, news: &__MODULE__.left/1}
    end

    update :system_remind do
      description "Sends the reminder that is due by the rule of the store."
      require_atomic? false
      change filter(expr(state == :open and not is_nil(left_at)))
      change {Remind, by: :rule}
    end

    update :remind do
      description "Sends the buyer a reminder now, with a code or without one."
      require_atomic? false
      accept []
      argument :code, :string, constraints: [max_length: 100]
      validate {TenantContext, require_master: false}
      change filter(expr(state == :open and not is_nil(left_at)))
      change {Remind, by: :person}
    end

    destroy :remove do
      description "Deletes a left cart with the email in it."
      validate {TenantContext, require_master: false}
      change filter(expr(is_nil(won_at)))
    end

    update :system_win do
      description "It is an order: it was won back."
      require_atomic? false
      accept [:won_order_id]
      change set_attribute(:won_at, &DateTime.utc_now/0)
      change set_attribute(:remind_at, nil)
      change {Tell, notice: Events.cart_recovered(), payload: &__MODULE__.facts/1}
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
      change set_attribute(:left_at, nil)
      change set_attribute(:remind_at, nil)
      change atomic_update(:version, expr(version + 1))
    end

    update :system_keep do
      description "Notes what changes nothing the buyer has to agree to: the tax that was counted, the try to pay, how far they came."
      accept [:tax, :attempt, :asked, :stage]
      change set_attribute(:left_at, nil)
      change set_attribute(:remind_at, nil)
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

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish :system_leave, ["cart", [nil, :site_id], "created"], transform: &Helpers.only_ids/1
    publish :system_leave, ["area", "carts", "changed"], transform: &Helpers.only_ids/1
    publish :system_remind, ["cart", [nil, :site_id], "updated"], transform: &Helpers.only_ids/1
    publish :system_remind, ["area", "carts", "changed"], transform: &Helpers.only_ids/1
    publish :remind, ["cart", [nil, :site_id], "updated"], transform: &Helpers.only_ids/1
    publish :remind, ["area", "carts", "changed"], transform: &Helpers.only_ids/1
    publish :system_win, ["cart", [nil, :site_id], "updated"], transform: &Helpers.only_ids/1
    publish :system_win, ["area", "carts", "changed"], transform: &Helpers.only_ids/1
    publish :remove, ["cart", [nil, :site_id], "destroyed"], transform: &Helpers.only_ids/1
    publish :remove, ["area", "carts", "changed"], transform: &Helpers.only_ids/1
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([
             :system_forgotten,
             :system_every,
             :system_leave,
             :system_remind,
             :system_win,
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

    attribute :left_at, :utc_datetime_usec do
      public? true
      description "The last press of a buyer who went away. Nil while they are in it."
    end

    attribute :remind_at, :utc_datetime_usec, description: "When the rule looks at it next."

    attribute :units, :integer,
      public?: true,
      description: "How many things it held as it was left."

    attribute :goods_worth, Amount do
      public? true
      description "What it held as it was left, at the prices it was filled at."
    end

    attribute :name, :string do
      public? true
      sensitive? true
      constraints max_length: 200
      description "What the buyer is called, as far as it was known when they left."
    end

    attribute :writes, :boolean do
      allow_nil? false
      public? true
      default false

      description "Whether the buyer said yes to emails when they left. It is asked again before each."
    end

    attribute :link_key, :string do
      allow_nil? false
      sensitive? true
      writable? false
      default &__MODULE__.new_key/0
      description "What opens it from a link a person of the store hands out."
    end

    attribute :won_at, :utc_datetime_usec, public?: true
    attribute :won_order_id, :uuid, public?: true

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

    belongs_to :from_cart, __MODULE__
    has_many :reminders, CartReminder, sort: :nth

    has_one :order, Order do
      destination_attribute :cart_id
    end

    has_many :attempts, Checkout do
      destination_attribute :cart_id
      filter expr(is_nil(for_order_id))
    end
  end

  calculations do
    calculate :listed?, :boolean do
      description "Whether it is one of the left carts: left now, or won back."

      calculation expr(
                    not is_nil(won_at) or (state == :open and not is_nil(left_at) and not done?)
                  )
    end

    calculate :found_by, :boolean do
      argument :text, :string, allow_nil?: false

      calculation expr(
                    contains(string_downcase(email), string_downcase(^arg(:text))) or
                      contains(string_downcase(name), string_downcase(^arg(:text))) or
                      exists(
                        lines,
                        contains(string_downcase(name), string_downcase(^arg(:text)))
                      )
                  )
    end

    calculate :standing, :atom do
      public? true
      constraints one_of: [:open, :reminded, :no_email, :no_yes, :won]
      description "How a left cart stands."

      calculation expr(
                    cond do
                      not is_nil(won_at) -> :won
                      reminded? -> :reminded
                      is_nil(email) -> :no_email
                      not writes -> :no_yes
                      true -> :open
                    end
                  )
    end

    calculate :done?, :boolean do
      description "Whether it is an order, or its money is on its way: nothing is put in it any more."

      calculation expr(
                    exists(order, true) or exists(attempts, state in [:waiting, :held, :settled])
                  )
    end
  end

  aggregates do
    count :lines_count, :lines, authorize?: false, multitenancy: :bypass

    first :holds, :lines, :name do
      sort inserted_at: :asc
      authorize? false
      multitenancy :bypass
      description "What the first line is called."
    end

    exists :reminded?, :reminders do
      authorize? false
      multitenancy :bypass
      description "Whether a reminder went out."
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

  @doc false
  def new_key, do: 32 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)

  @doc false
  def left(%{left_at: nil}), do: []
  def left(cart), do: [{Events.cart_left(), facts(cart)}]

  @doc "What a notice says of a cart: nothing of the buyer."
  @spec facts(struct()) :: %{cart: map()}
  def facts(cart) do
    names = [:id, :goods_worth, :units, :stage, :language, :left_at, :won_at, :won_order_id]
    %{cart: Map.take(cart, names)}
  end
end
