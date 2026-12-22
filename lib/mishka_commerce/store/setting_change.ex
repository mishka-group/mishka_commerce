# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.SettingChange do
  @moduledoc """
  A switch or a number of a store that somebody changed, as a row of the store's history
  (`MishkaCommerce.EventLog`). The value itself is a setting of the core, which keeps no history. This has no table:
  `MishkaCommerce.Settings.put/4` runs `:record` after each write, and AshEvents writes the row.

  The new value is kept for a switch, a number and a choice. A list defined with `items: true`, whose items are names
  and nothing a person typed, writes one row for each `item` that was `:added` or `:removed`. Another type may hold what
  a person typed, and only its key is kept.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshEvents.Events]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions

  @shop ["admin:dashboard:commerce:settings", "admin:api:commerce:settings"]

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:record]
  end

  actions do
    defaults [:read]

    create :record do
      description "Keeps in the history that a setting was changed."
      accept [:key, :value, :item, :change]
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if {AccessPermissions, permissions: @shop}
    end

    policy action(:record) do
      forbid_if always()
    end
  end

  multitenancy do
    strategy :context
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :key, :string, allow_nil?: false, public?: true
    attribute :value, :string, public?: true
    attribute :item, :string, public?: true
    attribute :change, :atom, public?: true, constraints: [one_of: [:added, :removed]]
  end
end
