# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Address do
  @moduledoc """
  Where a customer lives or is sent to. A customer has twenty at most; one may be where parcels go by itself
  (`default_ship`) and one where bills go (`default_bill`), and making one the default takes it off the
  other.

  An address the staff wrote may be no more than a city and a country. The checkout asks for the rest.

  A buyer reads and changes only their own (`my_…`), which is read off their account and never off an id
  they send.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.CustomerPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Buyers.Fragments.OfCustomer,
      MishkaCommerce.Buyers.Fragments.AddressBook
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Buyers.Changes.{Happened, OneDefault, OwnCustomer, StillHere}
  alias MishkaCommerce.Buyers.{Helpers, MoveAddresses}
  alias MishkaCommerce.Buyers.Signals.CustomerMerged
  alias MishkaCommerce.Buyers.Validations.{Country, RoomForOne}

  @fields [
    :name,
    :line1,
    :line2,
    :city,
    :region,
    :postcode,
    :country,
    :phone,
    :default_ship,
    :default_bill
  ]
  @needed dgettext_noop("errors", "is required")

  postgres do
    table "mishka_commerce_addresses"

    custom_indexes do
      index [:customer_id]
    end
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
    field :line1, :string, derives: "sanitize(trim, squish)"
    field :line2, :string, derives: "sanitize(trim, squish)"
    field :city, :string, derives: "sanitize(trim, squish)"
    field :region, :string, derives: "sanitize(trim, squish)"
    field :postcode, :string, derives: "sanitize(trim, squish, upcase)"
    field :country, :string, derives: "sanitize(trim, upcase)"
    field :phone, :string, derives: "sanitize(trim, squish)"
  end

  actions do
    read :my_addresses do
      description "The signed-in buyer's own addresses, the default first."
      prepare build(sort: [default_ship: :desc, inserted_at: :asc])
    end

    create :create do
      description "Adds an address to a customer."
      primary? true
      accept [:customer_id | @fields]
      validate {TenantContext, require_master: false}
      change StillHere
      change OneDefault
      change {Happened, kind: :address}
    end

    create :my_add_address do
      description "Adds an address to the signed-in buyer's own."
      accept @fields
      validate {TenantContext, require_master: false}
      change OwnCustomer
      change StillHere
      change OneDefault
      change {Happened, kind: :address}
    end

    create :system_add do
      description "Keeps the address of a checkout."
      accept [:customer_id | @fields]
      change StillHere
      change OneDefault
    end

    update :update do
      description "Changes an address of a customer."
      primary? true
      require_atomic? false
      accept @fields
      validate {TenantContext, require_master: false}
      change StillHere
      change OneDefault
      change {Happened, kind: :address}
    end

    update :send_here do
      description "Makes it the address the customer's parcels go to, instead of the one that was."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change StillHere
      change set_attribute(:default_ship, true)
      change OneDefault
      change {Happened, kind: :address, facts: %{"did" => "main"}}
    end

    update :my_update_address do
      description "Changes one of the signed-in buyer's own addresses."
      require_atomic? false
      accept @fields
      validate {TenantContext, require_master: false}
      change optimistic_lock(:version)
      change StillHere
      change OneDefault
      change {Happened, kind: :address}
    end

    update :system_move do
      description "Hands the address to the customer who stays."
      require_atomic? false
      accept [:customer_id, :default_ship, :default_bill]
    end

    update :system_not_default do
      description "Takes a default off, as another address gets it."
      require_atomic? false
      accept [:default_ship, :default_bill]
    end

    destroy :destroy do
      description "Takes an address off a customer. Their orders keep theirs."
      primary? true
      require_atomic? false
      validate {TenantContext, require_master: false}
      change {Happened, kind: :address}
    end

    destroy :my_remove_address do
      description "Takes one of the signed-in buyer's own addresses away."
      require_atomic? false
      validate {TenantContext, require_master: false}
      change {Happened, kind: :address}
    end

    action :system_follow_merge do
      description "Moves the addresses of the customer who was merged. Whoever stays keeps their defaults."
      argument :signal, CustomerMerged, allow_nil?: false
      run MoveAddresses
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "customers", "changed"], transform: &Helpers.of_customer/1
    publish_all :update, ["area", "customers", "changed"], transform: &Helpers.of_customer/1
    publish_all :destroy, ["area", "customers", "changed"], transform: &Helpers.of_customer/1
  end

  policies do
    policy action([:my_addresses, :my_update_address, :my_remove_address]) do
      forbid_unless actor_present()
      authorize_if expr(customer.user_id == ^actor(:id))
    end

    policy action(:my_add_address) do
      authorize_if actor_present()
    end

    policy action([:system_add, :system_move, :system_not_default, :system_follow_merge]) do
      forbid_if always()
    end
  end

  validations do
    validate present(:country), message: @needed, on: [:create, :update]
    validate {Country, attribute: :country}, on: [:create, :update], where: [changing(:country)]

    validate present([:line1, :city], at_least: 1),
      message: dgettext_noop("errors", "needs a street or a city"),
      on: [:create, :update]

    validate RoomForOne, on: [:create]
  end

  attributes do
    attribute :name, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 60
      description "Who it is for, when that is not the customer."
    end

    attribute :line1, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 120
    end

    attribute :line2, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 120
    end

    attribute :city, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 80
    end

    attribute :region, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 80
      description "The state, province or emirate, where an address has one."
    end

    attribute :postcode, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 16
    end

    attribute :country, :string do
      public? true
      constraints min_length: 2, max_length: 2
      description "The ISO 3166 code."
    end

    attribute :phone, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 32
    end

    attribute :default_ship, :boolean, allow_nil?: false, default: false, public?: true
    attribute :default_bill, :boolean, allow_nil?: false, default: false, public?: true
    update_timestamp :updated_at, public?: true
  end

  signals_in do
    from MishkaCommerce.Buyers.Signals do
      on :customer_merged, :system_follow_merge
    end
  end

  calculations do
    calculate :city_is, :string, expr(string_downcase(city)) do
      description "What a list of customers looks a city up by."
    end

    calculate :stands_at, :boolean do
      description "Whether it is this street and postcode, for the checkout's block."
      argument :line1, :string, allow_nil?: false
      argument :postcode, :string, allow_nil?: false, constraints: [allow_empty?: true]

      calculation expr(
                    string_downcase(line1) == ^arg(:line1) and
                      (postcode || "") == ^arg(:postcode)
                  )
    end
  end
end
