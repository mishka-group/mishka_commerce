# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.WebhookRejection do
  @moduledoc """
  How many messages in a provider's name were refused, a row for each provider, store, reason and day: the
  `:webhook_rejection` kind of `MishkaPay.Ash.Resource`. A wrong signature, an old one, a body that is too
  large. The message itself is never kept.

  A message no store has keys for has no `site_id`, and only a master sees it. A store's admin reads the
  store's own with `:latest`.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [MishkaPay.Ash.Resource]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Pay.Changes.OfTenant
  alias MishkaCommerce.Resources.Checks.Master

  @names ["admin:dashboard:commerce:payment", "admin:api:commerce:payment"]

  postgres do
    table "mishka_commerce_pay_rejections"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:site_id, :provider, :day]
    end
  end

  mishka_pay do
    kind :webhook_rejection
    code_interface?(false)
  end

  actions do
    read :read do
      description "Every refused message of the install."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :latest do
      description "What was refused for one provider of one store, the last 7 days."
      argument :site_id, :uuid, allow_nil?: false
      argument :provider, :string, allow_nil?: false
      prepare build(sort: [last_at: :desc], limit: 6)

      filter expr(
               site_id == ^arg(:site_id) and provider == ^arg(:provider) and
                 last_at > ago(7, :day)
             )
    end
  end

  policies do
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

    policy action(:count) do
      forbid_if always()
    end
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
      attribute_writable? false
    end
  end
end
