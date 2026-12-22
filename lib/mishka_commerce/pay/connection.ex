# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Connection do
  @moduledoc """
  A store's account with one payment provider: its two sets of keys, which of them the checkout uses (`mode`),
  and whether it takes new payments (`state`). One row for each provider of a store.

  ## Its keys

  `test_keys` and `live_keys` are maps with a field for each key of `MishkaCommerce.Pay.Keys`, the secret ones
  sealed by `MishkaCommerce.Resources.Changes.SealSecrets`. No action answers with them opened, they are not
  `public?`, so no JSON:API answer or export has them, and they are `sensitive? true`, so no log and no row of
  the event log does. Only `MishkaCommerce.Pay.Hooks.Credentials` opens them, for the store they belong to.

  A live key is refused among the test keys and the reverse
  (`MishkaCommerce.Pay.Validations.FittingKeys`).

  ## What a change does to payments that are open

    * `:set_mode` counts for the next checkout. A payment keeps the set it was made with, so a buyer who pays
      while the store changes mode, and every later refund, uses the keys it began with.
    * `:disconnect` stops new payments and keeps the keys: a message about a payment under way still arrives,
      and a refund still works. There is no destroy, for the same reason. `:connect` on a provider that was
      connected before turns it on again.

  A new connection starts in test mode, but for a provider that has none (`MishkaCommerce.Pay.Changes.OwnMode`).
  Each of these is in the event log with who did it.

  A write is announced as `commerce:connection:created|updated`, for one site too, and on the `payments` topic.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events],
    fragments: [MishkaCommerce.Resources.Fragments.PaymentPolicies]

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Pay.Changes.{KeepWays, OwnMode}
  alias MishkaCommerce.Pay.{Keys, Payment}
  alias MishkaCommerce.Pay.Validations.{FittingKeys, InstalledProvider, ReadyKeys}
  alias MishkaCommerce.Resources.Changes.SealSecrets

  @connect [:provider, :mode, :test_keys, :live_keys]
  @keys [:test_keys, :live_keys]

  postgres do
    table "mishka_commerce_pay_connections"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  events do
    event_log MishkaCommerce.EventLog

    only_actions [
      :connect,
      :master_connect,
      :save_keys,
      :set_mode,
      :reconnect,
      :disconnect
    ]
  end

  actions do
    read :read do
      description "The store's connections."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :of_provider do
      description "The store's connection with one provider, or none."
      get? true
      argument :provider, :string, allow_nil?: false
      filter expr(provider == ^arg(:provider))
    end

    create :connect do
      description "Connects a provider for the store, in test mode unless told."
      primary? true
      accept @connect
      change OwnMode
      validate InstalledProvider
      validate FittingKeys
      validate ReadyKeys
      change {SealSecrets, attribute: :test_keys, struct: &__MODULE__.keys_struct/1}
      change {SealSecrets, attribute: :live_keys, struct: &__MODULE__.keys_struct/1}
      change set_attribute(:connected_at, &DateTime.utc_now/0)
      change KeepWays
    end

    create :master_connect do
      description "Connects a provider for the store a master names."
      multitenancy :bypass
      accept [:site_id | @connect]
      validate {TenantContext, require_master: true}
      change OwnMode
      validate InstalledProvider
      validate FittingKeys
      validate ReadyKeys
      change TenantFromSite
      change {SealSecrets, attribute: :test_keys, struct: &__MODULE__.keys_struct/1}
      change {SealSecrets, attribute: :live_keys, struct: &__MODULE__.keys_struct/1}
      change set_attribute(:connected_at, &DateTime.utc_now/0)
      change KeepWays
    end

    update :save_keys do
      description "Saves the keys that were typed. A box left empty keeps the saved one."
      primary? true
      require_atomic? false
      accept @keys
      validate FittingKeys
      validate ReadyKeys
      change {SealSecrets, attribute: :test_keys, struct: &__MODULE__.keys_struct/1}
      change {SealSecrets, attribute: :live_keys, struct: &__MODULE__.keys_struct/1}
    end

    update :set_mode do
      description "Which set of keys the next checkout uses."
      require_atomic? false
      accept [:mode]
      validate ReadyKeys
    end

    update :reconnect do
      description "Takes new payments again."
      require_atomic? false
      accept []
      validate InstalledProvider
      validate ReadyKeys
      change set_attribute(:state, :on)
      change set_attribute(:connected_at, &DateTime.utc_now/0)
      change KeepWays
    end

    update :disconnect do
      description "Takes no new payments. What was paid stays, and can still be refunded."
      accept []
      change set_attribute(:state, :off)
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["connection", [nil, :site_id], "created"]
    publish_all :create, ["area", "payments", "changed"]
    publish_all :update, ["connection", [nil, :site_id], "updated"]
    publish_all :update, ["area", "payments", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :provider, :string do
      allow_nil? false
      public? true
      constraints max_length: 60
      description "The provider's id at mishka_pay: `stripe`."
    end

    attribute :state, :atom do
      allow_nil? false
      public? true
      default :on
      constraints one_of: [:on, :off]
      description "Whether it takes new payments."
    end

    attribute :mode, :atom do
      allow_nil? false
      public? true
      default :test
      constraints one_of: [:test, :live]
      description "Which set of keys the next checkout uses."
    end

    attribute :test_keys, :map, allow_nil?: false, default: %{}, sensitive?: true
    attribute :live_keys, :map, allow_nil?: false, default: %{}, sensitive?: true

    attribute :connected_at, :utc_datetime_usec, public?: true

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    has_many :payments, Payment do
      source_attribute :provider
      destination_attribute :provider
      filter expr(site_id == parent(site_id) and sale?)
    end
  end

  aggregates do
    count :gone_through, :payments do
      public? true
      filter expr(status in [:paid, :partially_refunded, :refunded, :authorized])
    end

    count :failed, :payments do
      public? true
      filter expr(status == :failed)
    end
  end

  identities do
    identity :one_per_provider, [:site_id, :provider]
  end

  @doc "The struct the keys of a connection are kept in, for `SealSecrets`."
  @spec keys_struct(Ash.Changeset.t()) :: module()
  def keys_struct(changeset),
    do: changeset |> Ash.Changeset.get_attribute(:provider) |> Keys.struct_of()
end
