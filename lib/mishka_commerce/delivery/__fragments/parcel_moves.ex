# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.ParcelMoves do
  @moduledoc """
  What is done to a parcel (`MishkaCommerce.Delivery.Shipment`), and the jobs that look after one on the road: they buy the labels somebody asked for, ask the
  couriers for news, and find the parcels nobody has heard of.
  """

  use Spark.Dsl.Fragment,
    of: Ash.Resource,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshOban]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Delivery.Changes.{Edited, GoneQuiet, Happens, Heard, Labelled, Looked}
  alias MishkaCommerce.Delivery.Changes.{Opened, Packed, Settled, Told}
  alias MishkaCommerce.Delivery.{ParcelFacts, Signals}
  alias MishkaCommerce.Orders.Signals, as: Orders
  alias MishkaCommerce.Resources.Changes.Tell

  @needed dgettext_noop("errors", "is required")
  @by_hand [:hand_over, :take_back, :open, :give, :arrive, :not_arrived, :lose, :come_back]
  @moved "When it is somewhere else now."

  oban do
    triggers do
      trigger :buy_wanted do
        action :system_buy_label
        read_action :system_of_all
        use_tenant_from_record? true
        lock_for_update? false
        where expr(not is_nil(label_wanted_at) and state == :packed)
        scheduler_cron "* * * * *"
        queue :commerce
        max_attempts 5
        scheduler_module_name MishkaCommerce.Delivery.Shipment.BuyWantedScheduler
        worker_module_name MishkaCommerce.Delivery.Shipment.BuyWantedWorker
      end

      trigger :look do
        action :system_look
        read_action :system_of_all
        use_tenant_from_record? true
        lock_for_update? false
        where expr(look_at <= now())
        scheduler_cron "*/10 * * * *"
        queue :commerce
        max_attempts 3
        scheduler_module_name MishkaCommerce.Delivery.Shipment.LookScheduler
        worker_module_name MishkaCommerce.Delivery.Shipment.LookWorker
      end

      trigger :go_quiet do
        action :system_quiet
        read_action :system_of_all
        use_tenant_from_record? true
        where expr(state in [:on_its_way, :out] and is_nil(quiet_at) and quiet_from <= now())
        scheduler_cron "*/15 * * * *"
        queue :commerce
        max_attempts 3
        scheduler_module_name MishkaCommerce.Delivery.Shipment.GoQuietScheduler
        worker_module_name MishkaCommerce.Delivery.Shipment.GoQuietWorker
      end
    end
  end

  actions do
    read :of_order do
      description "The parcels of one order, first to last."
      argument :order_id, :uuid, allow_nil?: false
      filter expr(order_id == ^arg(:order_id))
      prepare build(sort: [part: :asc])
    end

    read :system_of_all do
      description "The parcels of every store, for the jobs."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    read :system_packed_of_order do
      description "The parcels of an order that did not leave yet."
      argument :order_id, :uuid, allow_nil?: false
      filter expr(order_id == ^arg(:order_id) and state == :packed)
      pagination keyset?: true, required?: false
    end

    create :pack do
      description "Puts pieces of an order in a parcel: those of `pieces`, or all that nobody packed yet."
      primary? true
      allow_post_action_authorization? true
      accept [:order_id, :box_id, :weight_grams]

      argument :pieces, {:array, :map} do
        constraints min_length: 1,
                    items: [
                      fields: [
                        line_id: [type: :uuid, allow_nil?: false],
                        quantity: [type: :integer, allow_nil?: false, constraints: [min: 1]]
                      ]
                    ]
      end

      argument :words, :string, constraints: [max_length: 300]
      validate {TenantContext, require_master: false}
      validate present(:order_id), message: @needed
      change Packed
      emit Signals, :shipment_moved, dynamic?: true, description: @moved
      change {Tell, news: &ParcelFacts.news/1}
    end

    for {name, about} <- [
          hand_over: "The courier has it now. Its pieces leave the shelf.",
          take_back: "Takes that back, while the courier said nothing of it.",
          open: "Opens it again before it left. Its pieces wait to be packed.",
          give: "The buyer fetched it, and said its code.",
          arrive: "The buyer has it, though no courier said so.",
          not_arrived: "Takes that back.",
          lose: "It is lost on the way.",
          come_back: "It came back to the store."
        ] do
      update name do
        description about
        require_atomic? false
        accept []

        if name == :give do
          argument :code, :string, constraints: [max_length: 20], sensitive?: true
          argument :without_code, :boolean, default: false
        end

        argument :words, :string, constraints: [max_length: 300]
        validate {TenantContext, require_master: false}
        change {Happens, does: name}
        emit Signals, :shipment_moved, dynamic?: true, description: @moved
        change {Tell, news: &ParcelFacts.news/1}
      end
    end

    update :track do
      description "Its courier and number, typed by a person who bought the label somewhere else."
      require_atomic? false
      accept [:carrier, :carrier_name, :service, :tracking_number, :tracking_url]
      validate {TenantContext, require_master: false}
      validate present(:tracking_number), message: @needed
      change {Edited, what: :number}
      change {Tell, news: &ParcelFacts.changed/1}
    end

    update :weigh do
      description "Another box, or what the scale says."
      require_atomic? false
      accept [:box_id, :weight_grams]
      validate {TenantContext, require_master: false}
      change {Edited, what: :weight}
    end

    update :want_label do
      description "Has a job buy the label of the courier the buyer picked."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {Edited, what: :wanted}
    end

    update :buy_label do
      description "Buys the label of `service` of the courier `from` now. Asked twice it is bought once. Final."
      require_atomic? false
      accept []
      argument :from, :string, allow_nil?: false, constraints: [max_length: 80]
      argument :service, :string, allow_nil?: false, constraints: [max_length: 80]
      argument :ref, :string, constraints: [max_length: 200]
      validate {TenantContext, require_master: false}
      change Labelled
      change {Tell, news: &ParcelFacts.changed/1}
    end

    update :settle do
      description "Takes the pieces of a parcel off the shelf that left when the shelf had fewer."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change Settled
    end

    for {name, about} <- [
          ask_courier: "Asks the courier where it is, once.",
          report: "Tells the courier what went wrong with it, once."
        ] do
      update name do
        description about
        require_atomic? false
        accept []
        argument :words, :string, constraints: [max_length: 300]
        validate {TenantContext, require_master: false}
        if name == :report, do: validate(present(:words), message: @needed)
        change {Told, what: name}
      end
    end

    update :system_open do
      description "Opened as its order ended: its pieces are for sale again."
      require_atomic? false
      accept []
      change Opened
      emit Signals, :shipment_moved, dynamic?: true, description: @moved
      change {Tell, news: &ParcelFacts.news/1}
    end

    update :system_hear do
      description "Writes what the courier said of it, each thing once, and stands where the newest of it says."
      require_atomic? false
      accept []
      argument :scans, {:array, :struct}, allow_nil?: false
      argument :expected_at, :utc_datetime_usec
      change Heard
      emit Signals, :shipment_moved, dynamic?: true, description: @moved
      change {Tell, news: &ParcelFacts.news/1}
    end

    update :system_buy_label do
      description "Buys the label somebody asked for, or keeps why it could not be bought."
      require_atomic? false
      accept []
      change {Labelled, wanted: true}
      change {Tell, news: &ParcelFacts.changed/1}
    end

    update :system_look do
      description "Asks its courier for news."
      require_atomic? false
      accept []
      change Looked
    end

    update :system_quiet do
      description "Tells once that nothing was heard of it for too long."
      require_atomic? false
      accept []
      change GoneQuiet
      change {Tell, news: &ParcelFacts.quiet/1}
    end

    update :system_off_the_shelf do
      accept [:off_the_shelf]
    end

    update :system_resent do
      accept [:resent_order_id]
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action([
             :system_open,
             :system_hear,
             :system_buy_label,
             :system_look,
             :system_quiet,
             :system_off_the_shelf,
             :system_resent,
             :system_packed_of_order,
             :system_of_all
           ]) do
      forbid_if always()
    end
  end

  signals_in do
    from Orders do
      on :order_ended, :system_open,
        read_action: :system_packed_of_order,
        args: [order_id: :order_id]
    end
  end

  @doc "What a person does to a parcel that is there, by the name of the action."
  @spec by_hand() :: [atom()]
  def by_hand, do: @by_hand
end
