# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Box do
  @moduledoc """
  A box the store packs in. The `usual` one, of which there is one at most, adds its own weight to a cart before the
  delivery is worked out (`MishkaCommerce.Delivery.Rates`). Its `size` is what a person wrote, and `length_mm`, `width_mm` and
  `height_mm` are the same for a courier that counts by volume (`MishkaCommerce.Delivery.Size`).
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
      MishkaCommerce.Delivery.Fragments.BoxList
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Delivery.Calculations.WeightUnit
  alias MishkaCommerce.Delivery.Changes.{Sized, TheUsual}
  alias MishkaCommerce.Resources.Calculations.OwnLook

  @needed dgettext_noop("errors", "is required")
  @needed_fields [:name, :size, :weight_grams]
  @fields @needed_fields ++ [:color, :icon]

  postgres do
    table "mishka_commerce_boxes"
    identity_wheres_to_sql one_usual: "usual AND removed_at IS NULL"
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:create, :master_create, :update, :make_usual, :remove, :restore]
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
    field :size, :string, derives: "sanitize(trim, squish)"
    field :color, :string, derives: "sanitize(trim, downcase)"
  end

  actions do
    for {name, master?} <- [create: false, master_create: true] do
      create name do
        description "Adds a box. The first one is the usual one."
        primary? not master?
        multitenancy if(master?, do: :allow_global, else: :enforce)
        accept if(master?, do: [:site_id | @fields], else: @fields)
        validate {TenantContext, require_master: master?}
        for field <- @needed_fields, do: validate(present(field), message: @needed)
        change TenantFromSite
        change Sized
        change {TheUsual, way: :first}
      end
    end

    update :update do
      description "Changes it."
      primary? true
      require_atomic? false
      accept @fields
      validate {TenantContext, require_master: false}
      for field <- @needed_fields, do: validate(present(field), message: @needed)
      change Sized
    end

    update :make_usual do
      description "Packs an order in this one unless somebody says otherwise."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {TheUsual, way: :take}
    end

    update :system_unusual do
      description "Another one is the usual box now."
      require_atomic? false
      accept []
      change set_attribute(:usual, false)
    end
  end

  changes do
    change {TheUsual, way: :first}, on: [:update], where: action_is(:restore)
    change set_attribute(:usual, false), on: [:update], where: action_is(:remove)
  end

  policies do
    policy action(:system_unusual) do
      forbid_if always()
    end
  end

  attributes do
    attribute :name, :string, allow_nil?: false, public?: true, constraints: [max_length: 30]

    attribute :size, :string do
      allow_nil? false
      public? true
      constraints max_length: 24
      description "As the store writes it: \"20 × 15 × 10 cm\"."
    end

    for side <- [:length_mm, :width_mm, :height_mm],
        do: attribute(side, :integer, public?: true, writable?: false, constraints: [min: 1])

    attribute :weight_grams, :integer do
      allow_nil? false
      public? true
      constraints min: 1, max: 20_000
      description "What the empty box weighs."
    end

    attribute :usual, :boolean, allow_nil?: false, default: false, public?: true, writable?: false
  end

  calculations do
    calculate :weight_unit, :atom, WeightUnit,
      description: "In which unit the store writes a weight."

    calculate :look,
              :struct,
              {OwnLook,
               usual: "box",
               offered: ~w(box mail file gift layers route sandbox cup vase laptop puzzle tag)} do
      public? true
      filterable? false
      sortable? false
      constraints instance_of: MishkaCommerce.Catalogue.Look
      description "Its tile, such as an envelope for a padded mailer."
    end
  end

  identities do
    identity :one_per_store, [:id]

    identity :one_usual, [:site_id] do
      where expr(usual and is_nil(removed_at))
      message dgettext_noop("errors", "Another box was made the usual one meanwhile.")
    end
  end
end
