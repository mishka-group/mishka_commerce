# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Mailbox do
  @moduledoc """
  An address a store wrote to or was asked to write to, known by its hash alone (`MishkaCommerce.Store.Mailboxes`).
  It is one for a store and an address, apart from whatever the emails are about, so what its owner said is
  still known when a product, a request or a customer is gone.

    * `stopped_at`: the owner wants no email of the store but those of their own orders. Only the owner
      ends it: with the `key`, or signed in with that address confirmed;
    * `key`: what the stop link of every email carries. It never changes, so an old link works for good;
    * `asks` and `asks_since`: how many emails strangers could cause in a day.

  Its row is the lock of the address: whoever decides whether to write takes it first, so two who ask at once
  and a stop between them come one after the other.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    fragments: [MishkaCommerce.Resources.Fragments.SettingsPolicies]

  alias MishkaCommerce.Resources.Changes.LinkKey

  postgres do
    table "mishka_commerce_mailboxes"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  actions do
    read :read do
      description "The addresses of the store. Their hash and key are in no answer of an API."
      primary? true
    end

    action :public_stop do
      description "Stops every email of the store that is not about an order, by the key of the link in one."
      argument :key, :string, allow_nil?: false, sensitive?: true, constraints: [max_length: 80]

      run fn %{arguments: %{key: key}, tenant: site_id}, _context ->
        MishkaCommerce.Store.Mailboxes.stop(key, site_id)
      end
    end

    action :public_allow do
      description "Lets the store write again, by the same key."
      argument :key, :string, allow_nil?: false, sensitive?: true, constraints: [max_length: 80]

      run fn %{arguments: %{key: key}, tenant: site_id}, _context ->
        MishkaCommerce.Store.Mailboxes.allow(key, site_id)
      end
    end

    create :system_open do
      description "Makes the row of an address or finds it, and locks it until the transaction ends."
      primary? true
      accept [:address_hash]
      upsert? true
      upsert_identity :one_an_address
      upsert_fields [:updated_at]
      change LinkKey
    end

    update :system_set do
      description "Writes down a stop, its end, one more email, or the address by the spelling it is kept by now."
      primary? true
      accept [:address_hash, :stopped_at, :asks, :asks_since]
    end

    destroy :system_forget do
      description "Deletes an address nobody stopped."
      primary? true
    end
  end

  policies do
    policy action([:public_stop, :public_allow]) do
      authorize_if always()
    end

    policy action([:system_open, :system_set, :system_forget]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :address_hash, :binary, allow_nil?: false, sensitive?: true
    attribute :key, :string, allow_nil?: false, sensitive?: true, writable?: false
    attribute :stopped_at, :utc_datetime_usec
    attribute :asks, :integer, allow_nil?: false, default: 0
    attribute :asks_since, :utc_datetime_usec
    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  identities do
    identity :one_per_store, [:id]
    identity :one_an_address, [:address_hash]
    identity :one_a_key, [:key]
  end
end
