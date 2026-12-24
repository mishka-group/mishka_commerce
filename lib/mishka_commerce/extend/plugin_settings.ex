# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.PluginSettings do
  @moduledoc """
  What a store filled in for one of its plugins: one row for a plugin of a store, its `values` in the shape of the guarded_struct
  the plugin named (`settings:` of its `use`, `MishkaCommerce.Plugin.Base`).

  The form is made from that struct (`MishkaCommerceWeb.FieldTypes.StructFields`), and the save asks the struct again, whoever
  saves. Its secrets are sealed by `MishkaCommerce.Resources.Changes.SealSecrets`; `values` is no public attribute and
  `sensitive? true`, so no answer of an API, no log and no row of the history has it. The plugin reads its settings with
  `MishkaCommerce.Plugins.settings/2`.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events],
    fragments: [
      MishkaCommerce.Resources.Fragments.ExtendPolicies,
      MishkaCommerce.Extend.Fragments.SettingsForm
    ]

  @behaviour MishkaCommerce.Store.Told

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Extend.Installed
  alias MishkaCommerce.Extend.Validations.FittingSettings
  alias MishkaCommerce.Failure
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Resources.Changes.SealSecrets

  postgres do
    table "mishka_commerce_plugin_settings"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:create, :update]
  end

  actions do
    read :read do
      description "The settings of the store's plugins."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :of_plugin do
      description "The store's settings of one plugin, or none."
      get? true
      argument :plugin, :string, allow_nil?: false
      filter expr(plugin == ^arg(:plugin))
    end

    create :create do
      description "Keeps the first settings of a plugin."
      primary? true
      accept [:plugin, :values]
      validate FittingSettings
      change {SealSecrets, attribute: :values, struct: &__MODULE__.struct_of/1}
    end

    update :update do
      description "Keeps the settings of a plugin. An empty box of a secret keeps the saved one."
      primary? true
      require_atomic? false
      accept [:values]
      validate FittingSettings
      change {SealSecrets, attribute: :values, struct: &__MODULE__.struct_of/1}
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"
    publish_all :create, ["area", "plugins", "changed"]
    publish_all :update, ["area", "plugins", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :plugin, :string do
      allow_nil? false
      public? true
      constraints max_length: 120
      description "The key of the plugin."
    end

    attribute :values, :map, allow_nil?: false, default: %{}, sensitive?: true

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  identities do
    identity :one_per_plugin, [:site_id, :plugin]
  end

  @doc "The struct the settings of the row's plugin are kept in, for `SealSecrets`."
  @spec struct_of(Ash.Changeset.t()) :: module() | nil
  def struct_of(changeset) do
    case Ash.Changeset.get_attribute(changeset, :plugin) do
      "" <> key -> Installed.settings(key)
      nil -> nil
    end
  end

  @impl MishkaCommerce.Store.Told
  def told(_saved, _data, _name), do: gettext("The settings of a plugin were changed")

  @impl MishkaCommerce.Store.Told
  def told_in, do: gettext("Extend")

  @doc "Opens the settings of the plugin `key` in the store, as `MishkaCommerce.Plugins.settings/2` answers them."
  @spec opened(String.t(), String.t()) :: struct() | nil
  def opened(key, site_id) do
    with struct when struct != nil <- Installed.settings(key),
         {:ok, row} <-
           MishkaCommerce.plugin_settings(key, tenant: site_id, authorize?: false),
         {:ok, {:ok, settings}} <- Failure.guarded(struct, :builder, [values(row, struct)]) do
      settings
    else
      _nothing_that_fits -> nil
    end
  end

  defp values(nil, _struct), do: %{}

  defp values(%{values: values} = row, struct) do
    secrets = Secret.names(struct)

    for {name, value} <- values,
        {:ok, open} <- [opened(row, name, value, name in secrets)],
        into: %{},
        do: {name, open}
  end

  defp opened(row, name, value, true), do: Secret.open(value, Secret.place(row, :values, name))
  defp opened(_row, _name, value, false), do: {:ok, value}
end
