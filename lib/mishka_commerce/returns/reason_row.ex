# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.ReasonRow do
  @moduledoc """
  What a store changed about a reason to send something back (`MishkaCommerce.Returns.Reasons`): other words, another icon or
  colour, or that buyers do not see it. A row with `own` is a reason the store wrote itself.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    extensions: [GuardedStruct.AshResource],
    fragments: [MishkaCommerce.Resources.Fragments.ReturnPolicies]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Returns.Changes.OwnReason

  @needed dgettext_noop("errors", "is required")
  @said [:label, :icon, :colour, :faulty]

  postgres do
    table "mishka_commerce_return_reasons"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  guardedstruct do
    auto_wire true
    field :label, :string, derives: "sanitize(trim, squish)"
    field :colour, :string, derives: "sanitize(trim)"
  end

  actions do
    read :read do
      description "What the store changed, and its own reasons."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :say do
      description "Calls the reason `key` of a plugin something else, or shows it again."
      primary? true
      accept [:key, :hidden | @said]
      upsert? true
      upsert_identity :one_a_key
      upsert_fields [:hidden | @said]
      validate {TenantContext, require_master: false}
    end

    create :add do
      description "A reason of the store's own."
      accept @said
      validate {TenantContext, require_master: false}
      validate present(:label), message: @needed
      change OwnReason
    end

    update :change do
      description "Other words or looks, or hides it."
      primary? true
      accept [:hidden | @said]
      validate {TenantContext, require_master: false}
    end
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :key, :string, allow_nil?: false, public?: true, constraints: [max_length: 80]
    attribute :label, :string, public?: true, constraints: [max_length: 60]
    attribute :icon, :string, public?: true, constraints: [max_length: 60]

    attribute :colour, :string do
      public? true
      constraints match: ~r/\A#[0-9a-fA-F]{6}\z/
    end

    attribute :faulty, :boolean, public?: true, description: "None leaves it as its plugin says."
    attribute :hidden, :boolean, allow_nil?: false, default: false, public?: true
    attribute :own, :boolean, allow_nil?: false, default: false, public?: true, writable?: false
    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  identities do
    identity :one_a_key, [:key]
  end
end
