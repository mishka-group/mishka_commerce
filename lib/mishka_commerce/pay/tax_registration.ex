# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.TaxRegistration do
  @moduledoc """
  A place a store collects tax in, with the tax number it prints there. The place is registered at the tax
  service of the store's payment provider, which works the tax of each cart out; Commerce keeps no rate.

  No press asks the provider. `:collect` writes the row, `:starting`, and `:stop` makes it `:stopping`; both start the job
  `:tend`, which asks the tax service (`MishkaCommerce.Pay.TaxPlacing`) until the place is `:collecting` or `:stopped`.
  The identity `one_active` refuses a second person. What the service may be taxing is always one of `:of_mode`, with what
  is in the way (`trouble`): `:try_again` asks once more, and `:stop` ends a place at any moment. `:forget` is for one the
  service does not let go of, as when its keys are gone: the row is `:stopped`, and the seller ends it at the provider.

  A cart is taxed there from `:collecting` on, and an order that is placed never changes. Registering with the tax office
  itself stays the seller's job.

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
    extensions: [AshEvents.Events, AshOban],
    fragments: [
      MishkaCommerce.Resources.Fragments.PaymentPolicies,
      MishkaCommerce.Pay.Fragments.TaxPlaces
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  import AshOban.Changes.BuiltinChanges, only: [run_oban_trigger: 1]

  alias MishkaCommerce.Pay.Changes.{TaxAccount, TendTaxPlace}
  alias MishkaCommerce.Pay.Trouble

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
    only_actions [:collect, :stop, :forget, :write_number]
  end

  oban do
    triggers do
      trigger :tend do
        action :tend
        where expr(not is_nil(tend_at) and tend_at <= now())
        queue :commerce_pay
        scheduler_cron "* * * * *"
        max_attempts 1
        lock_for_update? false
        read_action :to_tend
        use_tenant_from_record? true
        worker_module_name __MODULE__.TendWorker
        scheduler_module_name __MODULE__.TendScheduler
      end
    end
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

    read :to_tend do
      description "The places of every store the job comes back to."
      multitenancy :allow_global
      pagination keyset?: true, required?: false
    end

    create :collect do
      description "Has the job start collecting tax in a place."
      primary? true
      accept [:country, :region, :tax_number]
      validate match(:country, ~r/\A[A-Z]{2}\z/)
      validate match(:region, ~r/\A[A-Z0-9]{1,3}\z/), where: present(:region)

      validate match(:tax_number, ~r/\A[\p{L}\p{N} .\/]+\z/u),
        where: present(:tax_number),
        message: @number_said

      change TaxAccount
      change set_attribute(:tend_at, &DateTime.utc_now/0)
      change run_oban_trigger(:tend)
    end

    update :stop do
      description "Has the job stop collecting tax there. Orders that are placed do not change."
      primary? true
      accept []
      change filter(expr(state in [:starting, :collecting]))
      change set_attribute(:state, :stopping)
      change set_attribute(:trouble, nil)
      change set_attribute(:tend_at, &DateTime.utc_now/0)
      change set_attribute(:tend_tries, 0)
      change run_oban_trigger(:tend)
    end

    update :try_again do
      description "Has the job ask the tax service once more, now."
      accept []
      change filter(expr(state in [:starting, :stopping]))
      change set_attribute(:trouble, nil)
      change set_attribute(:tend_at, &DateTime.utc_now/0)
      change set_attribute(:tend_tries, 0)
      change run_oban_trigger(:tend)
    end

    update :forget do
      description "Takes a place off the list that the tax service does not end. The seller ends it there."
      accept []
      change filter(expr(state == :stopping and not is_nil(trouble)))
      change set_attribute(:state, :stopped)
      change set_attribute(:stopped_at, &DateTime.utc_now/0)
      change set_attribute(:tend_at, nil)
    end

    update :tend do
      description "Brings the place to where a person wants it, at the tax service."
      accept []
      require_atomic? false
      transaction? false
      change TendTaxPlace
    end

    update :system_tended do
      description "Writes how far the place is at the tax service."

      accept [
        :state,
        :provider_ref,
        :started_at,
        :stopped_at,
        :trouble,
        :tend_at,
        :tend_tries,
        :asked_at
      ]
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
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action([:to_tend, :tend, :system_tended]) do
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
      constraints one_of: [:starting, :collecting, :stopping, :stopped]
    end

    attribute :trouble, :atom do
      public? true
      constraints one_of: Trouble.names()
      description "Why the tax service has not done it yet (`MishkaCommerce.Pay.Trouble`)."
    end

    attribute :tend_at, :utc_datetime_usec do
      description "When the job comes back to it."
    end

    attribute :tend_tries, :integer, allow_nil?: false, default: 0

    attribute :asked_at, :utc_datetime_usec do
      description "When the tax service was asked to start it, until its answer is known."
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
