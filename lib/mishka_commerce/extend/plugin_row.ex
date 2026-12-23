# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.PluginRow do
  @moduledoc """
  The plugins of the install as the rows of Extend, and one of them on its page: what it is and adds
  (`MishkaCommerce.Extend.Installed`), in which stores it is on, and how it did in the last thirty days
  (`MishkaCommerce.Extend.Health`). It has no table: the registry of mishka_installer has the list.

  A store's person sees their own store. A master on All stores sees every store of Commerce, with a switch for each.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Extend.{Health, Installed}
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Plugins
  alias MishkaCommerceWeb.Parts.Extend.{PluginLine, PluginWords}
  alias MishkaCommerceWeb.Shared.StoreName
  alias MishkaCommerceWeb.Templates.Actions.Switches
  alias MishkaCommerceWeb.Templates.Gallery

  @typedoc "A store the reader sees, and whether the plugin is on there."
  @type store :: %{site_id: String.t(), name: String.t(), on: boolean()}

  mishka_gervaz do
    table do
      identity do
        name :commerce_plugins
        route "/admin/dashboard/commerce/extend"
        stream_name :commerce_plugins
      end

      source do
        read_in_process true

        actions do
          read :read
          get :read
          destroy :read
        end
      end

      columns do
        default_sort place: :asc

        column :name do
          label fn -> dgettext("mishka_gervaz", "Plugin") end
        end
      end

      row_actions do
        action :switch do
          type Switches
          event "plugin_switch"
          payload &PluginWords.switches/1
        end
      end

      filters do
        filter :only, :text do
          visible false
          apply fn query, value, _state -> Ash.Query.set_argument(query, :only, value) end
        end
      end

      row do
        path fn plugin -> PluginWords.path(plugin.id) end
      end

      pagination do
        type :load_more
        page_size 50

        ui do
          show_total false
        end
      end

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No plugin here"), icon: "puzzle"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Gallery

        template_options card: PluginLine,
                         entry: {PluginWords, :entry},
                         columns: 1,
                         gap: 0,
                         plain: true,
                         testid: "commerce-extend-plugins",
                         row_label: :name,
                         empty_text: &PluginWords.empty/0
      end
    end
  end

  actions do
    read :read do
      description "The plugins of the install, as the store of the reader has them."
      primary? true
      argument :only, :string
      pagination offset?: true, required?: false, countable: false, default_limit: 50

      prepare fn query, %{actor: actor} ->
        Ash.DataLayer.Simple.set_data(query, rows(query, actor))
      end
    end
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions,
                    permissions: ["admin:dashboard:commerce:extend", "admin:api:commerce:extend"]}
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    attribute :id, :string, primary_key?: true, allow_nil?: false, public?: true
    attribute :place, :integer, public?: true
    attribute :name, :string, public?: true
    attribute :summary, :string, public?: true
    attribute :maker, :string, public?: true
    attribute :version, :string, public?: true
    attribute :mark, :term, public?: true
    attribute :parts, :term, public?: true
    attribute :switch, :boolean, public?: true
    attribute :always_on, :boolean, public?: true
    attribute :started, :boolean, public?: true
    attribute :settings, :atom, public?: true
    attribute :stores, :term, public?: true
    attribute :health, :term, public?: true
  end

  defp rows(_query, nil), do: []

  defp rows(query, actor) do
    case FormStore.of(query.tenant, actor) do
      {:ok, nil} -> rows(query, actor, nil, stores(actor))
      {:ok, site_id} -> rows(query, actor, site_id, [site_id])
      :error -> []
    end
  end

  defp rows(query, actor, tenant, site_ids) do
    days = Health.rows(tenant: tenant, actor: actor)
    named = for site_id <- site_ids, do: {site_id, StoreName.of(site_id)}

    Installed.all()
    |> Enum.map(&row(&1, days, named))
    |> Enum.filter(&shown?(&1, Ash.Query.get_argument(query, :only)))
    |> Enum.with_index(&%{&1 | place: &2})
  end

  defp stores(actor),
    do:
      for(
        %{site_id: site_id} <- MishkaCommerce.store_profiles_of_every_store!(actor: actor),
        do: site_id
      )

  defp row(plugin, days, named) do
    struct!(__MODULE__,
      id: plugin.key,
      name: plugin.name,
      summary: plugin.summary,
      maker: plugin.maker,
      version: plugin.version,
      mark: plugin.mark,
      parts: plugin.parts,
      switch: plugin.switch,
      always_on: plugin.always_on,
      started: plugin.started,
      settings: plugin.settings,
      stores:
        for(
          {site_id, name} <- named,
          do: %{site_id: site_id, name: name, on: on?(plugin, site_id)}
        ),
      health: Health.of(days, plugin.key)
    )
  end

  defp on?(%{started: false}, _site_id), do: false

  defp on?(%{switch: true, modules: modules}, site_id),
    do: Enum.any?(modules, &(Plugins.contract?(&1) and Plugins.on?(&1, site_id)))

  defp on?(_plain_hook, _site_id), do: true

  defp shown?(row, "on"), do: on_somewhere?(row)
  defp shown?(row, "off"), do: not on_somewhere?(row)
  defp shown?(row, "failing"), do: Health.failing?(row.health)
  defp shown?(_row, _all), do: true

  @doc "Whether the plugin is on in a store the reader sees."
  @spec on_somewhere?(t()) :: boolean()
  def on_somewhere?(%{stores: stores}), do: Enum.any?(stores, & &1.on)
end
