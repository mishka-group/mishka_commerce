# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.TrackingEvent do
  @moduledoc """
  One thing that happened to a parcel: a scan of the courier, or what a person of the store pressed. The rows are only ever added.

  `key` is what makes a scan one scan: the courier's own id of it, or what it said and when. The database holds one row for each, so a scan that is told twice is
  there once (`MishkaCommerce.Delivery.Tracking`).

  `place` and `words` are the courier's. A person of the store and the buyer read them; no log, event or telemetry has them.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Resources.Fragments.DeliveryPolicies,
      MishkaCommerce.Delivery.Fragments.OfShipment,
      MishkaCommerce.Delivery.Fragments.ScanList
    ]

  alias MishkaCmsCore.Accounts.User
  alias MishkaCommerce.Resources.Calculations.DoneBy

  @scans [:label, :picked_up, :moving, :out, :missed, :delivered, :back, :lost, :note]
  @by_hand [:packed, :opened, :taken_back, :not_arrived, :given, :asked, :reported]

  postgres do
    table "mishka_commerce_tracking_events"

    references do
      reference :actor, on_delete: :nilify
    end

    custom_indexes do
      index [:shipment_id, :at]
    end
  end

  actions do
    create :system_write do
      primary? true
      accept [:shipment_id, :key, :kind, :by, :actor_id, :place, :words, :at]
    end
  end

  attributes do
    attribute :key, :string, allow_nil?: false, constraints: [max_length: 200]

    attribute :kind, :atom,
      allow_nil?: false,
      public?: true,
      constraints: [one_of: @scans ++ @by_hand]

    attribute :by, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:courier, :person, :system]
    end

    for {name, length} <- [place: 200, words: 300] do
      attribute name, :string do
        public? true
        sensitive? true
        filterable? false
        sortable? false
        constraints max_length: length
      end
    end

    attribute :at, :utc_datetime_usec do
      allow_nil? false
      public? true
      description "When it happened, not when it was told."
    end

    create_timestamp :inserted_at, public?: true
  end

  relationships do
    belongs_to :actor, User do
      domain MishkaCmsCore.Accounts
      attribute_public? true
    end
  end

  calculations do
    calculate :done_by, :term, {DoneBy, of: :actor_id} do
      public? true
      description "Who did it, as far as the reader may know."
    end
  end

  identities do
    identity :once, [:shipment_id, :key]
  end

  @doc "What a courier can say of a parcel."
  @spec scans() :: [atom()]
  def scans, do: @scans
end
