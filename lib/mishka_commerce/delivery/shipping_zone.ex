# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.ShippingZone do
  @moduledoc """
  A part of the world the store delivers to: a name, its countries (`MishkaCommerce.Delivery.ZoneCountry`) and its
  rates (`MishkaCommerce.Delivery.ShippingRate`). A buyer sees the rates of the zone the address is in.

  ## Its countries

  A country is in one zone of the store at most, and a zone has one country at least, whoever saves at the same
  moment: the database decides the first, a lock on both zones the second (`MishkaCommerce.Delivery.Places`). The code
  `"*"` is every country that is in no other zone.

  A paused zone keeps its countries and offers nothing. A deleted one gives them up, and takes them back when it is
  restored, unless another zone took one of them meanwhile.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshEvents.Events, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.DeliveryPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Resources.Fragments.OwnTile,
      MishkaCommerce.Delivery.Fragments.Kept,
      MishkaCommerce.Delivery.Fragments.TakenAway,
      MishkaCommerce.Delivery.Fragments.ZoneList
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Delivery.Calculations.WeightUnit
  alias MishkaCommerce.Delivery.Changes.ZonePlaces
  alias MishkaCommerce.Delivery.{ShippingRate, ZoneCountry}
  alias MishkaCommerce.Resources.Calculations.OwnLook

  @fields [:name, :color, :icon]
  @needed dgettext_noop("errors", "is required")
  @pick_one dgettext_noop("errors", "Pick at least one country.")

  postgres do
    table "mishka_commerce_shipping_zones"
  end

  events do
    event_log MishkaCommerce.EventLog

    only_actions [
      :create,
      :master_create,
      :update,
      :pause,
      :resume,
      :take_in,
      :let_out,
      :remove,
      :restore
    ]
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
    field :color, :string, derives: "sanitize(trim, downcase)"
  end

  actions do
    for {name, master?} <- [create: false, master_create: true] do
      create name do
        description "Makes a zone of countries that are in no other one."
        primary? not master?
        multitenancy if(master?, do: :allow_global, else: :enforce)
        accept if(master?, do: [:site_id | @fields], else: @fields)
        argument :countries, {:array, :string}, constraints: [max_length: 260]
        validate {TenantContext, require_master: master?}
        validate present(:name), message: @needed
        validate present(:countries), message: @pick_one
        validate argument_does_not_equal(:countries, []), message: @pick_one
        change TenantFromSite
        change {ZonePlaces, way: :new}
      end
    end

    update :update do
      description "Gives it another name, colour or icon."
      primary? true
      require_atomic? false
      accept @fields
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
    end

    for {name, paused?} <- [pause: true, resume: false] do
      update name do
        description "Stops offering its rates, or offers them again."
        require_atomic? false
        accept []
        validate {TenantContext, require_master: false}
        change set_attribute(:paused, paused?)
      end
    end

    for name <- [:take_in, :let_out] do
      update name do
        description "Takes a country in, from another zone when it is in one, or lets one go."
        require_atomic? false
        accept []
        argument :country, :string, allow_nil?: false, constraints: [max_length: 2]
        validate {TenantContext, require_master: false}
        change {ZonePlaces, way: name}
      end
    end
  end

  changes do
    change {ZonePlaces, way: :remove}, on: [:update], where: action_is(:remove)
    change {ZonePlaces, way: :restore}, on: [:update], where: action_is(:restore)
  end

  attributes do
    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 40
      description "For the team. A buyer never reads it."
    end

    attribute :paused, :boolean,
      allow_nil?: false,
      default: false,
      public?: true,
      writable?: false
  end

  relationships do
    has_many :places, ZoneCountry, destination_attribute: :zone_id

    has_many :rates, ShippingRate do
      destination_attribute :zone_id
      filter expr(is_nil(removed_at))
      sort position: :asc, id: :asc
    end
  end

  calculations do
    calculate :weight_unit, :atom, WeightUnit,
      description: "In which unit the store writes a weight."

    calculate :look,
              :struct,
              {OwnLook,
               usual: "globe",
               offered: ~w(globe pin home truck route send cloud sun flag store cart star)} do
      public? true
      filterable? false
      sortable? false
      constraints instance_of: MishkaCommerce.Catalogue.Look
      description "Its tile: what every page draws of it."
    end
  end

  aggregates do
    list :countries, :places, :country do
      sort country: :asc
      authorize? false
      multitenancy :bypass
      public? true
      description "The codes of its countries, `*` for every other one."
    end

    count :offered_count, :rates do
      filter expr(offered)
      authorize? false
      multitenancy :bypass
      public? true
    end
  end

  identities do
    identity :one_per_store, [:id]
  end
end
