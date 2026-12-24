# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Customer do
  @moduledoc """
  Somebody who bought from a store or was added by its staff. A customer belongs to one store: the same
  person in two stores is two customers, and neither store learns of the other.

  ## With and without an account

  A guest is a customer with no `user_id`. An account of the site takes its customer over only once its
  email is proven, through `MishkaCommerce.Buyers.open_account/2`; typing the address at checkout never does
  (ADR 0021). One email is one customer of a store, and one account too. An erased customer and one that was
  merged into another no longer hold theirs.

  ## Who may see what

  The staff needs `admin:dashboard:commerce:customer`. A buyer reads and changes their own row alone
  (`:my_profile`, `:my_update`), and of it only what they gave: the tags, the block, its reason and
  the other facts of `staff_only/0` are the store's own words about them, behind a field policy.

  What a person can be known by is `sensitive?`, so no error and no log prints it, and no filter or sort from
  outside asks about it. A list finds and orders with private calculations that take the text (`found_by`,
  `by_name`).

  ## Two people at once

  A form's save, a block and the tax are refused over a newer one (`version`). A tag is added to the tags as
  they are now, so two people tagging at once both succeed. A merge locks both customers.

  ## Merging

  `:merge` moves everything of `other_id` to this customer in one transaction, and is final
  (`MishkaCommerce.Buyers.Merge`). The other row stays, with `merged_into_id`, so an old link opens the one
  who stays.

  ## Real time

  A write is told on the `customers` topic with ids alone, and to the tables that follow
  `commerce:customer` without a word of whose it was.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshOban, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.CustomerPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Buyers.Fragments.CustomerList,
      MishkaCommerce.Custom.Fragments.OnCustomers
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext

  alias MishkaCommerce.Amount

  alias MishkaCommerce.Buyers.{
    Address,
    Consent,
    CustomerEvent,
    CustomerNote,
    Helpers,
    Merge,
    SegmentMember,
    Signals,
    Spellings,
    StoreCredit
  }

  alias MishkaCommerce.Buyers.Calculations.{Credit, InOtherLetters}
  alias MishkaCommerce.Buyers.Changes.{FirstFacts, Happened, StillHere, Tagged}
  alias MishkaCommerce.Buyers.Types.Email
  alias MishkaCommerce.Buyers.Validations.EmailIsTheirs
  alias MishkaCommerce.Custom.Helpers.Follow
  alias MishkaCommerce.Events
  alias MishkaCommerce.Resources.Changes.Ask
  alias MishkaCommerce.Resources.Types.Language

  @names ["admin:dashboard:commerce:customer", "admin:api:commerce:customer"]
  @contact [:name, :local_name, :email, :phone, :language]
  @staff_only [
    :tags,
    :blocked,
    :block_reason,
    :no_tax,
    :no_tax_reason,
    :custom
  ]
  @needed dgettext_noop("errors", "is required")
  @email ~r/\A[^\s@,;:<>()"']+@[^\s@,;:<>()"'.]+(\.[^\s@,;:<>()"'.]+)+\z/u

  postgres do
    table "mishka_commerce_customers"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    custom_statements do
      statement :custom_fields do
        up Follow.up("mishka_commerce_customers", :customer)
        down Follow.down("mishka_commerce_customers")
      end
    end

    identity_wheres_to_sql one_email: "erased_at IS NULL AND merged_into_id IS NULL"

    references do
      reference :site, on_delete: :delete
      reference :user, on_delete: :nilify

      reference :merged_into,
        on_delete: :delete,
        match_with: [site_id: :site_id],
        match_type: :simple
    end

    custom_indexes do
      index [:inserted_at]
      index [:merged_into_id]
      index [:tags], using: "gin", all_tenants?: true
    end
  end

  oban do
    scheduled_actions do
      schedule :mend_emails, "@reboot" do
        action :system_mend_emails
        queue :commerce
        max_attempts 3
        worker_module_name MishkaCommerce.Buyers.Customer.MendEmailsWorker
      end
    end
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
    field :local_name, :string, derives: "sanitize(trim, squish)"
    field :email, :string, derives: "sanitize(trim, downcase)"
    field :phone, :string, derives: "sanitize(trim, squish)"
    field :language, :string, derives: "sanitize(trim)"
    field :tax_number, :string, derives: "sanitize(trim, squish, upcase)"
  end

  actions do
    read :read do
      description "Every customer of the store, the ones that were merged into another too."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :list do
      description "The store's customers, without the ones that were merged into another."
      filter expr(is_nil(merged_into_id))
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :master_list do
      description "The customers of every store, for a master, without the merged ones."
      filter expr(is_nil(merged_into_id))
      multitenancy :bypass
      pagination offset?: true, keyset?: true, required?: false, countable: true
      validate {TenantContext, require_master: true}
    end

    read :untaxed do
      description "The store's customers whose orders have no tax."
      filter expr(pays_no_tax and is_nil(merged_into_id))
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :merged_with do
      description "The customers that were merged into this one."
      argument :id, :uuid, allow_nil?: false
      filter expr(merged_into_id == ^arg(:id))
      prepare build(sort: [updated_at: :desc])
    end

    read :my_profile do
      description "The signed-in buyer's own row."
      get? true
      filter expr(user_id == ^actor(:id) and is_nil(erased_at) and is_nil(merged_into_id))
    end

    create :create do
      description "Adds a customer by hand, with what is known of them."
      primary? true
      accept @contact
      argument :city, :string, constraints: [max_length: 80], sensitive?: true
      argument :country, :string, constraints: [min_length: 2, max_length: 2], sensitive?: true
      argument :tag, :string, sensitive?: true
      argument :agreed, :boolean, default: false
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      validate present(:email), message: @needed
      change FirstFacts
      change {Happened, kind: :added}
    end

    create :master_create do
      description "Adds a customer to any store, for a master."
      accept [:site_id | @contact]
      argument :city, :string, constraints: [max_length: 80], sensitive?: true
      argument :country, :string, constraints: [min_length: 2, max_length: 2], sensitive?: true
      argument :tag, :string, sensitive?: true
      argument :agreed, :boolean, default: false
      validate {TenantContext, require_master: true}
      validate present(:name), message: @needed
      validate present(:email), message: @needed
      change TenantFromSite
      change FirstFacts
      change {Happened, kind: :added}
    end

    create :system_enter do
      description "The customer of a proven or a typed email, made when the store has none."
      accept @contact ++ [:user_id]
      upsert? true
      upsert_identity :one_email
      upsert_fields []
      return_skipped_upsert? true
      validate present(:email)
    end

    update :update do
      description "Saves who a customer is and how to reach them."
      primary? true
      require_atomic? false
      accept @contact
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      validate present(:email), message: @needed
      validate EmailIsTheirs
      change StillHere
      change {Happened, kind: :changed}
    end

    update :my_update do
      description "Saves what a buyer says of themself. Their email is their account's."
      require_atomic? false
      accept [:name, :local_name, :phone, :language]
      validate present(:name), message: @needed
      change optimistic_lock(:version)
      change StillHere
      change {Happened, kind: :changed}
    end

    update :add_tag do
      description "Adds one tag to the tags as they are now."
      require_atomic? false
      accept []
      argument :tag, :string, allow_nil?: false, sensitive?: true
      validate {TenantContext, require_master: false}
      change StillHere
      change {Tagged, way: :add}
      change {Happened, kind: :tagged}
    end

    update :remove_tag do
      description "Takes one tag off the tags as they are now."
      require_atomic? false
      accept []
      argument :tag, :string, allow_nil?: false, sensitive?: true
      validate {TenantContext, require_master: false}
      change StillHere
      change {Tagged, way: :remove}
      change {Happened, kind: :untagged}
    end

    update :block do
      description "Refuses the customer's next orders, and says why to the staff."
      require_atomic? false
      accept [:block_reason]
      validate {TenantContext, require_master: false}
      validate present(:block_reason), message: @needed
      change optimistic_lock(:version)
      change StillHere
      change set_attribute(:blocked, true)
      change {Happened, kind: :blocked}
    end

    update :unblock do
      description "Lets the customer buy again."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change optimistic_lock(:version)
      change StillHere
      change set_attribute(:blocked, false)
      change set_attribute(:block_reason, nil)
      change {Happened, kind: :unblocked}
    end

    update :set_tax_number do
      description "Saves the number a company is taxed by."
      require_atomic? false
      accept [:tax_number]
      validate {TenantContext, require_master: false}
      change optimistic_lock(:version)
      change StillHere
      change {Happened, kind: :tax_number}
    end

    update :stop_tax do
      description "Takes no tax from the customer from now on, and says why."
      require_atomic? false
      accept [:no_tax_reason]
      validate {TenantContext, require_master: false}
      validate present(:no_tax_reason), message: @needed
      change optimistic_lock(:version)
      change StillHere
      change set_attribute(:no_tax, true)
      change {Happened, kind: :tax_stopped}
    end

    update :charge_tax do
      description "Takes tax from the customer again."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change optimistic_lock(:version)
      change StillHere
      change set_attribute(:no_tax, false)
      change set_attribute(:no_tax_reason, nil)
      change {Happened, kind: :tax_charged}
    end

    update :merge do
      description "Moves everything of another customer of the store here. Final."
      require_atomic? false
      accept []
      argument :other_id, :uuid, allow_nil?: false
      argument :email_of, :atom, default: :kept, constraints: [one_of: [:kept, :other]]
      argument :name_of, :atom, default: :kept, constraints: [one_of: [:kept, :other]]
      validate {TenantContext, require_master: false}
      change optimistic_lock(:version)
      change {Ask, question: Events.customer_before_merge(), payload: &Merge.asked/2, on: :id}
      change Merge

      emit Signals, :customer_merged,
        dynamic?: true,
        description: "Once both customers are locked."

      change {Happened, kind: :merged}
    end

    update :system_claim do
      description "Gives a guest's row to the account whose email was proven."
      require_atomic? false
      accept [:user_id]
      filter expr(is_nil(user_id) and is_nil(erased_at) and is_nil(merged_into_id))
      change {Happened, kind: :claimed}
    end

    update :system_new_email do
      description "Follows the account to the new address it proved."
      require_atomic? false
      accept [:email]
      change {Happened, kind: :changed}
    end

    update :system_respell do
      description "Writes the email as it is kept now, for a row from before (`MishkaCommerce.Buyers.Spellings`)."
      accept [:email]
    end

    action :system_mend_emails do
      description "Writes the emails of every store as they are kept now, once a node starts."
      run fn _input, _context -> Spellings.mend_all() end
    end

    update :system_give_way do
      description "Marks the row as merged into another, inside the merge."
      require_atomic? false
      accept [:merged_into_id, :email, :name]
      change set_attribute(:user_id, nil)
    end

    update :system_follow do
      description "Points a row merged earlier at the customer who stays now."
      accept [:merged_into_id]
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([:my_profile, :my_update]) do
      forbid_unless actor_present()
      authorize_if expr(user_id == ^actor(:id))
    end

    policy action([
             :system_enter,
             :system_claim,
             :system_new_email,
             :system_respell,
             :system_mend_emails,
             :system_give_way,
             :system_follow
           ]) do
      forbid_if always()
    end
  end

  field_policies do
    field_policy @staff_only do
      authorize_if {AccessPermissions, permissions: @names}
    end

    field_policy :* do
      authorize_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["customer", [nil, :site_id], "created"], transform: &Helpers.only_ids/1
    publish_all :create, ["area", "customers", "created"], transform: &Helpers.only_ids/1
    publish_all :update, ["customer", [nil, :site_id], "updated"], transform: &Helpers.only_ids/1
    publish_all :update, ["area", "customers", "changed"], transform: &Helpers.only_ids/1
  end

  validations do
    validate match(:email, @email),
      message: dgettext_noop("errors", "is not an email address"),
      where: changing(:email)
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :email, Email do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 254

      description "As it is compared: `MishkaCommerce.Buyers.Helpers.email/1`. Nothing once the person was erased."
    end

    attribute :name, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 60
    end

    attribute :local_name, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 60
      description "The name as they write it themself, in their own script."
    end

    attribute :phone, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 32
    end

    attribute :language, Language do
      public? true
      description "The language they are written to in, a code of the site's."
    end

    attribute :tags, {:array, :string} do
      allow_nil? false
      default []
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 20, items: [max_length: 24]
      description "The store's own words to group customers by."
    end

    attribute :blocked, :boolean do
      allow_nil? false
      default false
      public? true
      filterable? false
      sortable? false
      description "Whether the checkout refuses them."
    end

    attribute :block_reason, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 120
    end

    attribute :no_tax, :boolean do
      allow_nil? false
      default false
      public? true
      filterable? false
      sortable? false
    end

    attribute :no_tax_reason, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 120
    end

    attribute :tax_number, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 24
      description "The number a company is taxed by, printed on its papers."
    end

    attribute :custom, :map do
      allow_nil? false
      default %{}
      public? true
      sensitive? true
      filterable? false
      sortable? false
      description "The values of the store's own fields, by the field's key."
    end

    attribute :erased_at, :utc_datetime_usec do
      description "When the person was erased. Their orders stay, with no name on them."
    end

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    belongs_to :user, User do
      domain MishkaCmsCore.Accounts
      description "Their account of the site, once its email was proven. Nobody for a guest."
    end

    belongs_to :merged_into, __MODULE__ do
      description "The customer everything of this one moved to."
    end

    has_many :addresses, Address

    has_one :main_address, Address do
      from_many? true
      sort default_ship: :desc, inserted_at: :asc
      description "The address their parcels go to, or the first one there is."
    end

    has_many :notes, CustomerNote
    has_many :consents, Consent
    has_many :credits, StoreCredit
    has_many :history, CustomerEvent
    has_many :memberships, SegmentMember
  end

  calculations do
    calculate :pays_no_tax, :boolean, expr(no_tax) do
      description "What the Tax page counts by."
    end

    calculate :found_by, :boolean do
      description "Whether `text` is in the name, the email, a tag or the city of an address."
      argument :text, :string, allow_nil?: false, constraints: [max_length: 200]

      calculation expr(
                    contains(string_downcase(name), string_downcase(^arg(:text))) or
                      contains(string_downcase(local_name), string_downcase(^arg(:text))) or
                      contains(email, string_downcase(^arg(:text))) or
                      fragment(
                        "EXISTS (SELECT 1 FROM unnest(?) AS t(tag) WHERE position(lower(?) in lower(t.tag)) > 0)",
                        tags,
                        ^arg(:text)
                      ) or
                      exists(
                        addresses,
                        contains(city_is, string_downcase(^arg(:text)))
                      )
                  )
    end

    calculate :by_name, :string, expr(string_downcase(name)) do
      description "What a list is put in the order of the names by."
    end

    calculate :takes_emails, :boolean, expr(exists(consents, kind == :email and agreed)) do
      description "Whether they said yes to news by email, and did not take it back."
    end

    calculate :known_as, :string, expr(string_downcase(name) <> " " <> (email || "")) do
      description "What a picker of a customer searches in."
    end

    calculate :email_is, :string, expr(email) do
      description "The email as Commerce's own lookups compare it."
    end

    calculate :in_other_letters, :boolean, InOtherLetters do
      description "Whether its email has letters beside a to z."
    end

    calculate :credit, Amount, Credit do
      description "The store credit they have, or nil without a line."
    end

    calculate :has_credit, :boolean, expr(credit_worth > 0) do
      description "What a list is put in the order of the credit by first, before the currency and the sum."
    end

    calculate :is_tagged, :boolean do
      description "Whether they have the tag, however its letters are written."
      argument :tag, :string, allow_nil?: false, constraints: [max_length: 200]

      calculation expr(
                    fragment(
                      "EXISTS (SELECT 1 FROM unnest(?) AS t(tag) WHERE lower(t.tag) = lower(?))",
                      tags,
                      ^arg(:tag)
                    )
                  )
    end

    calculate :is_blocked, :boolean, expr(blocked)
    calculate :is_erased, :boolean, expr(not is_nil(erased_at))
    calculate :has_account, :boolean, expr(not is_nil(user_id))
  end

  aggregates do
    sum :credit_worth, :credits, :worth do
      authorize? false
      multitenancy :bypass

      description "What their store credit is worth as a number, for a sort and a filter, or nil without a line."
    end

    first :credit_currency, :credits, :currency do
      sort inserted_at: :desc
      authorize? false
      multitenancy :bypass
      description "The currency of it: the one of the last line."
    end

    first :city, :addresses, :city do
      sort default_ship: :desc, inserted_at: :asc
      authorize? false
      multitenancy :bypass
    end

    first :country, :addresses, :country do
      sort default_ship: :desc, inserted_at: :asc
      authorize? false
      multitenancy :bypass
    end

    count :notes_count, :notes, authorize?: false, multitenancy: :bypass
  end

  identities do
    identity :one_per_store, [:id]

    identity :one_email, [:email] do
      where expr(is_nil(erased_at) and is_nil(merged_into_id))
      message dgettext_noop("errors", "is the email of a customer you have already")
    end

    identity :one_account, [:user_id] do
      message dgettext_noop("errors", "has a customer of this store already")
    end
  end

  @doc "What the store writes about a buyer and never shows them."
  @spec staff_only() :: [atom()]
  def staff_only, do: @staff_only
end
