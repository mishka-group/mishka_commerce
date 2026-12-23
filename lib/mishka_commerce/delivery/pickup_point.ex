# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.PickupPoint do
  @moduledoc """
  A place where a buyer fetches the order, for free: its address, when it is open and how soon an order is ready.

  A store that offers pickup (`MishkaCommerce.Delivery.on?/2`) keeps one place at least, so the last one is not
  deleted: pickup is switched off instead (`MishkaCommerce.Delivery.Validations.NotTheLast`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshEvents.Events, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.DeliveryPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Delivery.Fragments.Kept,
      MishkaCommerce.Delivery.Fragments.TakenAway,
      MishkaCommerce.Delivery.Fragments.PickupList
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Delivery.Validations.NotTheLast

  @needed dgettext_noop("errors", "is required")
  @fields [:name, :address, :hours, :ready_in]

  postgres do
    table "mishka_commerce_pickup_points"
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:create, :master_create, :update, :remove, :restore]
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
    field :address, :string, derives: "sanitize(trim)"
    field :hours, :string, derives: "sanitize(trim, squish)"
  end

  actions do
    for {name, master?} <- [create: false, master_create: true] do
      create name do
        description "Adds a pickup place."
        primary? not master?
        multitenancy if(master?, do: :allow_global, else: :enforce)
        accept if(master?, do: [:site_id | @fields], else: @fields)
        validate {TenantContext, require_master: master?}
        change TenantFromSite
      end
    end

    update :update do
      description "Changes it."
      primary? true
      require_atomic? false
      accept @fields
      validate {TenantContext, require_master: false}
    end
  end

  validations do
    for field <- [:name, :address, :hours] do
      validate present(field),
        on: [:create, :update],
        where: action_is([:create, :master_create, :update]),
        message: @needed
    end

    validate NotTheLast,
      on: [:update],
      where: action_is(:remove),
      before_action?: true
  end

  attributes do
    attribute :name, :string, allow_nil?: false, public?: true, constraints: [max_length: 40]
    attribute :address, :string, allow_nil?: false, public?: true, constraints: [max_length: 160]

    attribute :hours, :string do
      allow_nil? false
      public? true
      constraints max_length: 60
      description "When it is open, in the store's own words."
    end

    attribute :ready_in, :atom do
      allow_nil? false
      default :two_hours
      public? true
      constraints one_of: [:hour, :two_hours, :four_hours, :next_day]
      description "How soon an order can be fetched. `next_day` is the next working day."
    end
  end

  identities do
    identity :one_per_store, [:id]
  end
end
