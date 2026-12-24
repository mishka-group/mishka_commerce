# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.ApiKey do
  @moduledoc """
  An API key of a store: what it is called, what it may do and until when. It opens this store alone.

  The key itself is shown once, as it is made (`MishkaCommerce.Extend.Changes.MakeKey`): it is in the metadata
  `:plaintext_api_key` of the record `:create` answers and nowhere else. The row has only its SHA-256 and its last four
  letters, so nobody reads it again, a master neither. A lost key is revoked and made anew.

  A key stops working the moment it is revoked or its day comes (`live`). The row stays, so the history of the store still
  says whose it was. `MishkaCommerce.Extend.Keys` answers which key a caller holds and what it may do.

  It may never do more than the person who made it (`MishkaCommerce.Extend.Rights`), then and later: `rights` is what it was given, and
  `lost` what of that opens nothing now.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    primary_read_warning?: false,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.DeveloperPolicies,
      MishkaCommerce.Extend.Fragments.KeyScreen
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  @behaviour MishkaCommerce.Store.Told

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Extend.Calculations.LostRights
  alias MishkaCommerce.Extend.Changes.MakeKey
  alias MishkaCommerce.Extend.Rights
  alias MishkaCommerce.Extend.Validations.OwnRights
  alias MishkaCommerce.Resources.Calculations.DoneBy

  @needed dgettext_noop("errors", "is required")

  postgres do
    table "mishka_commerce_api_keys"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    identity_wheres_to_sql one_name: "revoked_at IS NULL"
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:create, :revoke]
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
  end

  actions do
    read :read do
      description "The keys that were not revoked, the newest first."
      primary? true
      filter expr(is_nil(revoked_at))
      prepare build(sort: [inserted_at: :desc, id: :desc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :system_by_hash do
      description "The live key with this fingerprint, of whichever store it is."
      get? true
      multitenancy :bypass_all
      argument :key_hash, :binary, allow_nil?: false, sensitive?: true
      filter expr(key_hash == ^arg(:key_hash) and live)
    end

    create :create do
      description "Makes a key. The key itself is in the metadata `:plaintext_api_key` of the answer, this once."
      primary? true
      accept [:name, :rights]

      argument :days, :integer do
        description "In how many days it ends. Without it the key does not end."
        constraints min: 1, max: 3_650
      end

      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed

      validate attribute_does_not_equal(:rights, []) do
        message dgettext_noop("errors", "Pick at least one thing it may do.")
      end

      validate OwnRights
      change MakeKey
    end

    update :revoke do
      description "Stops the key for good."
      accept []
      change set_attribute(:revoked_at, &DateTime.utc_now/0)
    end

    update :system_used do
      description "Notes that the key was used, at most once a minute."
      accept []
      change atomic_update(:last_used_at, expr(now()))
    end
  end

  policies do
    policy action([:system_by_hash, :system_used]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["api_key", [nil, :site_id], "created"]
    publish_all :create, ["area", "deliveries", "changed"]
    publish_all :update, ["api_key", [nil, :site_id], "updated"]
  end

  attributes do
    uuid_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 40
    end

    attribute :key_hash, :binary do
      allow_nil? false
      sensitive? true
      description "The SHA-256 of the key. The key itself is never kept."
    end

    attribute :last4, :string, allow_nil?: false, public?: true, constraints: [max_length: 4]

    attribute :rights, {:array, :string} do
      allow_nil? false
      public? true
      default []
      constraints items: [match: ~r/\A(#{Enum.join(Rights.all(), "|")})\z/]
    end

    attribute :made_by_id, :uuid, public?: false
    attribute :last_used_at, :utc_datetime_usec, public?: true
    attribute :ends_at, :utc_datetime_usec, public?: true
    attribute :revoked_at, :utc_datetime_usec, public?: true

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at
  end

  calculations do
    calculate :live,
              :boolean,
              expr(is_nil(revoked_at) and (is_nil(ends_at) or ends_at > now())) do
      description "Whether it opens the store now."
    end

    calculate :made_by, :term, {DoneBy, of: :made_by_id}

    calculate :lost, {:array, :string}, LostRights do
      description "The rights it was given that its maker does not hold any more, so it does not either."
    end
  end

  identities do
    identity :one_hash, [:key_hash], all_tenants?: true

    identity :one_name, [:site_id, :name] do
      where expr(is_nil(revoked_at))
      message "There is a key with this name already."
    end
  end

  @impl MishkaCommerce.Store.Told
  def told(:create, _data, name), do: gettext("The API key {$name} was made", name: said(name))
  def told(:revoke, _data, name), do: gettext("The API key {$name} was revoked", name: said(name))
  def told(_other, _data, _name), do: nil

  @impl MishkaCommerce.Store.Told
  def told_in, do: gettext("Developers")

  defp said(nil), do: gettext("without a name")
  defp said(name), do: name
end
