# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.ShippingRate do
  @moduledoc """
  One line a buyer may pick at the checkout, "Standard, 3 to 5 days, $6.00", for the countries of one zone
  (`MishkaCommerce.Delivery.ShippingZone`).

  How its price is worked out is its `kind` (`MishkaCommerce.Delivery.Kinds`): `standard`, one price with more for
  each kilogram after the first; `by_total`, a price for each size of cart; or a plugin's
  (`MishkaCommerce.Plugin.Rate`). With the built-in ones the delivery can be free from an amount.

  The amounts are in the `currency` of the store on the day the rate was made, which the store cannot change while it
  has one. A buyer sees the rates in the order of `position`, and the first is picked.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshEvents.Events, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.DeliveryPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Delivery.Fragments.Kept,
      MishkaCommerce.Delivery.Fragments.Offered,
      MishkaCommerce.Delivery.Fragments.TakenAway,
      MishkaCommerce.Delivery.Fragments.RateList
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery.Calculations.WeightUnit
  alias MishkaCommerce.Delivery.Changes.{OfItsKind, Placed}
  alias MishkaCommerce.Delivery.{Kinds, ShippingZone}
  alias MishkaCommerce.Delivery.Validations.{Fits, Priced}
  alias MishkaCommerce.Resources.Changes.SealSecrets
  alias MishkaCommerce.Store.Changes.InCurrency
  alias MishkaCommerce.Store.Validations.OfStore

  @amounts [:price, :per_kg, :free_from]
  @needed dgettext_noop("errors", "is required")
  @fields [
    :name,
    :takes,
    :kind,
    :price,
    :per_kg,
    :free_from,
    :steps,
    :data,
    :offered
  ]

  postgres do
    table "mishka_commerce_shipping_rates"

    references do
      reference :zone, on_delete: :delete
    end

    check_constraints do
      check_constraint :price, "shipping_rate_amounts",
        check: "(price).amount >= 0 AND (per_kg).amount >= 0 AND (free_from).amount >= 0",
        message: "is less than nothing"

      check_constraint :price, "shipping_rate_one_currency",
        check:
          "(price).currency_code = currency AND (per_kg).currency_code = currency AND (free_from).currency_code = currency",
        message: "is in another currency than the rate"
    end

    custom_indexes do
      index [:zone_id, :position]
    end
  end

  events do
    event_log MishkaCommerce.EventLog

    only_actions [
      :create,
      :master_create,
      :update,
      :offer,
      :withhold,
      :put_first,
      :put_back,
      :remove,
      :restore
    ]
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
    field :takes, :string, derives: "sanitize(trim, squish)"

    sub_field :steps, {:array, :map}, structs: true, authorized_fields: true do
      field :from, :map, enforce: true, validator: {Amount, :kept_field}
      field :price, :map, enforce: true, validator: {Amount, :kept_field}
    end
  end

  actions do
    for {name, master?} <- [create: false, master_create: true] do
      create name do
        description "Adds a rate to a zone, after its others."
        primary? not master?
        multitenancy if(master?, do: :allow_global, else: :enforce)
        accept if(master?, do: [:site_id, :zone_id | @fields], else: [:zone_id | @fields])
        validate {TenantContext, require_master: master?}
        validate present(:name), message: @needed
        validate present(:takes), message: @needed
        change TenantFromSite
        change {InCurrency, amounts: @amounts}
        validate {OfStore, fields: @amounts}
        validate Fits
        change OfItsKind
        change {SealSecrets, attribute: :data, struct: &__MODULE__.data_struct/1}
        validate Priced
        change {Placed, at: :last}
      end
    end

    update :update do
      description "Changes it, for new carts."
      primary? true
      require_atomic? false
      accept @fields
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      validate present(:takes), message: @needed
      validate {OfStore, fields: @amounts}
      validate Fits
      change OfItsKind
      change {SealSecrets, attribute: :data, struct: &__MODULE__.data_struct/1}
      validate Priced
    end

    update :put_first do
      description "Shows it above the others, so it is the one that is picked for the buyer."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {Placed, at: :first}
    end

    update :put_back do
      description "Undoes `:put_first`."
      require_atomic? false
      accept [:position]
      validate {TenantContext, require_master: false}
    end
  end

  attributes do
    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 40
      description "What the buyer reads."
    end

    attribute :takes, :string do
      allow_nil? false
      public? true
      constraints max_length: 24
      description "How long it takes, in the store's own words: \"3 to 5 days\"."
    end

    attribute :kind, :string do
      allow_nil? false
      default "standard"
      public? true
      constraints max_length: 60
      description "How its price is worked out (`MishkaCommerce.Delivery.Kinds`)."
    end

    attribute :price, Amount do
      allow_nil? false
      public? true
      constraints min: 0
    end

    attribute :per_kg, Amount do
      allow_nil? false
      public? true
      constraints min: 0
      description "What each kilogram after the first adds."
    end

    attribute :free_from, Amount do
      allow_nil? false
      public? true
      constraints min: 0
      description "What the items come to for a free delivery, 0 for never."
    end

    attribute :steps, {:array, :map} do
      allow_nil? false
      default []
      public? true
      constraints max_length: 6

      description "`from` and `price` of each step of `by_total`, the lowest first, each as `Amount.kept/1` keeps it."
    end

    attribute :data, :map do
      allow_nil? false
      default %{}
      public? true
      sensitive? true
      description "What a plugin's kind keeps, checked by its own struct (`OfItsKind`)."
    end

    attribute :currency, :string do
      allow_nil? false
      writable? false
      public? true
      constraints min_length: 3, max_length: 3
    end

    attribute :offered, :boolean, allow_nil?: false, default: true, public?: true
    attribute :position, :integer, allow_nil?: false, default: 0, public?: true
  end

  relationships do
    belongs_to :zone, ShippingZone, allow_nil?: false, attribute_public?: true
  end

  calculations do
    calculate :weight_unit, :atom, WeightUnit,
      description: "In which unit the store writes a weight."

    calculate :picked,
              :boolean,
              expr(offered and not exists(zone.rates, offered and position < parent(position))) do
      description "Whether it is the first of its zone on offer, which is picked for the buyer."
    end
  end

  identities do
    identity :one_per_store, [:id]
  end

  @doc "The struct a plugin's kind keeps its fields in, for `SealSecrets`; nil for a built-in kind."
  @spec data_struct(Ash.Changeset.t()) :: module() | nil
  def data_struct(changeset),
    do: changeset |> Ash.Changeset.get_attribute(:kind) |> Kinds.fields(changeset.tenant)
end
