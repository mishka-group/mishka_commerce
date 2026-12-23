# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.InboxEvent do
  @moduledoc """
  Every message a payment provider sent for a store and whose signature was right: the `:inbox` kind of
  `MishkaPay.Ash.Resource`. A message is kept once, then worked by a job that tries again when something is
  down, so the provider has its answer at once and nothing is lost.

  It is a table of the whole install, as mishka_pay asks: a message comes before anybody is signed in. Its
  `site_id` says which store it is about (`MishkaCommerce.Pay.Tenant`), and only a message for a store of
  Commerce is ever kept (`MishkaCommerce.Pay.Hooks.WebhookReceived`).

  A store's admin reads the store's own with `:latest` and nothing else, without `last_error`: what a listener or a
  provider said when a message failed is text for the log, and can name what is not the store's. The rest is the jobs' and a
  master's, who may run a failed one again (`:process`), skip it and bring it back.

  Its two jobs run in Commerce's own queue, `commerce_pay`, not in the `mishka_pay_inbox` mishka_pay names:
  two extensions that declare one queue stop the CMS at boot (`FRICTION.md`). mishka_pay adds a job of its own only where
  the resource has none of that name, so the host has no queue to name.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    notifiers: [Ash.Notifier.PubSub],
    extensions: [MishkaPay.Ash.Resource, AshOban]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Pay.Changes.OfTenant
  alias MishkaCommerce.Pay.Preparations.NoErrorText
  alias MishkaCommerce.Resources.Checks.Master

  @names ["admin:dashboard:commerce:payment", "admin:api:commerce:payment"]
  @machine [:receive, :note_error, :answered, :fail, :forget]

  postgres do
    table "mishka_commerce_pay_events"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:site_id, :provider, :inserted_at]
    end
  end

  mishka_pay do
    kind :inbox
    code_interface?(false)
  end

  oban do
    triggers do
      trigger :process do
        action :process
        where expr(status == :pending)
        queue :commerce_pay
        max_attempts 10
        on_error :fail
        worker_module_name __MODULE__.ProcessWorker
        scheduler_module_name __MODULE__.ProcessScheduler
      end

      trigger :forget do
        action :forget
        where expr(status == :processed and processed_at < ago(30, :day))
        queue :commerce_pay
        max_attempts 3
        scheduler_cron "@daily"
        worker_module_name __MODULE__.ForgetWorker
        scheduler_module_name __MODULE__.ForgetScheduler
      end
    end
  end

  actions do
    read :read do
      description "Every store's messages."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :latest do
      description "The latest messages of one provider for one store, the newest first."
      argument :site_id, :uuid, allow_nil?: false
      argument :provider, :string, allow_nil?: false

      prepare build(
                sort: [inserted_at: :desc],
                limit: 6,
                select: [:id, :site_id, :provider, :type, :status, :processed_at, :inserted_at]
              )

      prepare NoErrorText
      filter expr(site_id == ^arg(:site_id) and provider == ^arg(:provider))
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action(:read) do
      authorize_if Master
    end

    policy action(:latest) do
      authorize_if {AccessPermissions, permissions: @names}
    end

    policy action(:latest) do
      authorize_if Master
      authorize_if expr(site_id == ^actor(:site_id))
    end

    policy action(@machine) do
      forbid_if always()
    end

    policy action([:process, :skip, :bring_back]) do
      authorize_if Master
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["pay_event", [nil, :site_id], "created"]
    publish_all :create, ["area", "payments", "changed"]
    publish_all :update, ["pay_event", [nil, :site_id], "updated"]
  end

  changes do
    change OfTenant, on: [:create]
  end

  attributes do
    uuid_v7_primary_key :id
  end

  relationships do
    belongs_to :site, MishkaCmsCore.Runtime.Site do
      domain MishkaCmsCore.Runtime
      allow_nil? false
      attribute_writable? false
    end
  end
end
