# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.TaxRegistration do
  @moduledoc """
  A place a store collects tax in, with the tax number it prints there. The place is registered at the tax
  service of the store's payment provider, which works the tax of each cart out; Commerce keeps no rate.

  `:collect` writes the row first, `:starting`, so a second person is refused by the database, then asks the
  provider outside the transaction: the place is `:collecting` when it agreed, and the row goes away when it
  refused. `:stop` tells the provider first. A cart is taxed there from then on, and an order that is placed never
  changes. Registering with the tax office itself stays the seller's job.

  A place is collected once for each set of keys (`key_set`): the provider's test account and its live one know
  nothing of each other.

  A write is announced as `commerce:tax_registration:created|updated`, for one site too, and on the `payments`
  topic.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events],
    fragments: [
      MishkaCommerce.Resources.Fragments.PaymentPolicies,
      MishkaCommerce.Pay.Fragments.TaxPlaces
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Pay.Changes.AtTaxService

  @number_said dgettext_noop(
                 "errors",
                 "A tax number has only letters, numbers, spaces, dots and slashes."
               )

  postgres do
    table "mishka_commerce_tax_registrations"
    repo Application.compile_env!(:mishka_cms_core, :repo)
    identity_wheres_to_sql one_active: "state <> 'stopped'"

    references do
      reference :site, on_delete: :delete
    end
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:collect, :stop, :write_number]
  end

  actions do
    read :read do
      description "The places the store collects tax in, and those it stopped."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :of_mode do
      description "The places the store collects tax in now, with one set of keys."
      argument :key_set, :atom, constraints: [one_of: [:test, :live]]
      pagination offset?: true, keyset?: true, required?: false, countable: true
      filter expr(state != :stopped and key_set == ^arg(:key_set))
    end

    create :collect do
      description "Starts collecting tax in a place, at the tax service first."
      primary? true
      accept [:country, :region, :tax_number]
      validate match(:country, ~r/\A[A-Z]{2}\z/)
      validate match(:region, ~r/\A[A-Z0-9]{1,3}\z/), where: present(:region)

      validate match(:tax_number, ~r/\A[\p{L}\p{N} .\/]+\z/u),
        where: present(:tax_number),
        message: @number_said

      change {AtTaxService, call: :collect}
    end

    update :stop do
      description "Stops collecting tax there. Orders that are placed do not change."
      primary? true
      require_atomic? false
      accept []
      validate attribute_does_not_equal(:state, :stopped)
      change {AtTaxService, call: :stop}
    end

    update :system_started do
      description "The tax service agreed."
      accept [:provider_ref]
      change set_attribute(:state, :collecting)
      change set_attribute(:started_at, &DateTime.utc_now/0)
    end

    destroy :system_undo do
      description "The tax service refused, so it was never a place."
    end

    update :write_number do
      description "Writes the store's tax number of a place."
      accept [:tax_number]
      require_atomic? false

      validate match(:tax_number, ~r/\A[\p{L}\p{N} .\/]+\z/u),
        where: present(:tax_number),
        message: @number_said
    end
  end

  policies do
    policy action([:system_started, :system_undo]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["tax_registration", [nil, :site_id], "created"]
    publish_all :create, ["area", "payments", "changed"]
    publish_all :update, ["tax_registration", [nil, :site_id], "updated"]
    publish_all :update, ["area", "payments", "changed"]
    publish_all :destroy, ["tax_registration", [nil, :site_id], "destroyed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :country, :string do
      allow_nil? false
      public? true
      description "The two letters of the country."
    end

    attribute :region, :string do
      public? true
      description "The state or the province, where the tax is a region's."
    end

    attribute :tax_number, :string do
      public? true
      constraints max_length: 30
      description "The store's number at the tax office there."
    end

    attribute :state, :atom do
      allow_nil? false
      public? true
      default :starting
      constraints one_of: [:starting, :collecting, :stopped]
    end

    attribute :provider, :string, allow_nil?: false, public?: true
    attribute :provider_ref, :string, public?: true

    attribute :key_set, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:test, :live]
    end

    attribute :started_at, :utc_datetime_usec, public?: true
    attribute :stopped_at, :utc_datetime_usec, public?: true

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  identities do
    identity :one_active, [:site_id, :key_set, :country, :region],
      where: expr(state != :stopped),
      nils_distinct?: false,
      message: dgettext_noop("errors", "The store collects tax there already.")
  end
end
