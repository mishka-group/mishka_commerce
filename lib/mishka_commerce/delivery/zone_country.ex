# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.ZoneCountry do
  @moduledoc """
  A country of a zone (`MishkaCommerce.Delivery.ShippingZone`), or `"*"` for every country no other zone has.

  `live` is off while its zone is deleted. The database takes one live row for a country and a store, so a country is
  never in two zones, also when two people save at once. Only `MishkaCommerce.Delivery.Places` writes here.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Resources.Fragments.DeliveryPolicies,
      MishkaCommerce.Delivery.Fragments.Kept
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Delivery.ShippingZone

  postgres do
    table "mishka_commerce_zone_countries"
    identity_wheres_to_sql one_zone: "live"

    references do
      reference :zone, on_delete: :delete
    end

    check_constraints do
      check_constraint :country, "zone_country_code",
        check: "country ~ '^([A-Z]{2}|[*])$'",
        message: "is no country"
    end

    custom_indexes do
      index [:zone_id]
    end
  end

  actions do
    create :system_add do
      description "Puts a country in a zone."
      accept [:zone_id, :country]
    end

    update :system_move do
      description "Moves it to another zone."
      accept [:zone_id]
    end

    update :system_live do
      description "Gives it up with its zone, or takes it back."
      accept [:live]
    end

    destroy :system_drop do
      description "Takes a country out of its zone."
    end
  end

  policies do
    policy action([:system_add, :system_move, :system_live, :system_drop]) do
      forbid_if always()
    end
  end

  attributes do
    attribute :country, :string do
      allow_nil? false
      public? true
      constraints max_length: 2
    end

    attribute :live, :boolean, allow_nil?: false, default: true, public?: true
  end

  relationships do
    belongs_to :zone, ShippingZone, allow_nil?: false, attribute_public?: true
  end

  identities do
    identity :one_zone, [:country] do
      where expr(live)
      message dgettext_noop("errors", "is in another zone already")
    end
  end
end
