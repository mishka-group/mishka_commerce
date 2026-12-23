# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.LocalDelivery do
  @moduledoc """
  How a store brings orders near it itself, one row a store: to whom (`by` its postcodes or a distance), for how much
  (0 is free), from which cart on and when it arrives.

  What a postcode of the list takes is said in `MishkaCommerce.Delivery.Near`. A distance counts only where a plugin measures how
  far the buyer is (`MishkaCommerce.Plugin.Distance`), since Commerce looks no address up on a map (ADR 0030).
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
      MishkaCommerce.Delivery.Fragments.LocalForm
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery.Changes.TidyPostcodes
  alias MishkaCommerce.Delivery.Validations.Reaches
  alias MishkaCommerce.Store.Changes.InCurrency
  alias MishkaCommerce.Store.Validations.OfStore

  @amounts [:price, :smallest]
  @fields [:by, :postcodes, :distance, :price, :smallest, :arrives]

  postgres do
    table "mishka_commerce_local_deliveries"

    check_constraints do
      check_constraint :price, "local_delivery_amounts",
        check: "(price).amount >= 0 AND (smallest).amount >= 0",
        message: "is less than nothing"

      check_constraint :price, "local_delivery_one_currency",
        check: "(price).currency_code = currency AND (smallest).currency_code = currency",
        message: "is in another currency than the store"
    end
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:create, :master_create, :update, :offer, :withhold]
  end

  guardedstruct do
    auto_wire true
    field :postcodes, {:array, :string}
  end

  actions do
    for {name, master?} <- [create: false, master_create: true] do
      create name do
        description "Starts delivering near the shop."
        primary? not master?
        multitenancy if(master?, do: :allow_global, else: :enforce)
        accept if(master?, do: [:site_id | @fields], else: @fields)
        validate {TenantContext, require_master: master?}
        change TenantFromSite
        change {InCurrency, amounts: @amounts}
        validate {OfStore, fields: @amounts}
        change TidyPostcodes
        validate Reaches
      end
    end

    update :update do
      description "Changes to whom, for how much and when, for new carts."
      primary? true
      require_atomic? false
      accept @fields
      validate {TenantContext, require_master: false}
      validate {OfStore, fields: @amounts}
      change TidyPostcodes
      validate Reaches
    end
  end

  attributes do
    attribute :offered, :boolean,
      allow_nil?: false,
      default: true,
      public?: true,
      writable?: false

    attribute :by, :atom do
      allow_nil? false
      default :postcode
      public? true
      constraints one_of: [:postcode, :distance]
    end

    attribute :postcodes, {:array, :string} do
      allow_nil? false
      default []
      public? true
      constraints items: [max_length: 1_000]
    end

    attribute :distance, :integer do
      public? true
      constraints min: 1, max: 100

      description "How far around the shop, in the store's own unit: kilometres, or miles where it weighs in pounds."
    end

    attribute :price, Amount do
      allow_nil? false
      public? true
      constraints min: 0
    end

    attribute :smallest, Amount do
      allow_nil? false
      public? true
      constraints min: 0
      description "What the items come to at least."
    end

    attribute :arrives, :atom do
      allow_nil? false
      default :next
      public? true
      constraints one_of: [:same, :next, :pick]
      description "The same day, the next working day, or a day the buyer picks at the checkout."
    end

    attribute :currency, :string do
      allow_nil? false
      writable? false
      public? true
      constraints min_length: 3, max_length: 3
    end
  end

  identities do
    identity :one_for_store, [:site_id] do
      message dgettext_noop("errors", "The store delivers near the shop already.")
    end
  end
end
