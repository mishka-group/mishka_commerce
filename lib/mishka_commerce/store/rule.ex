# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Rule do
  @moduledoc """
  The card "Rules of the store": what Commerce does by itself, as switches and numbers. It has no table. A row is a
  setting an area defines (`c:MishkaCommerce.Area.settings/0`) with one of the four groups, so a lane adds a rule
  with one definition and reads it with `MishkaCommerce.Settings.get/2`:

      Settings.define("commerce.orders.archive", :boolean,
        default: true,
        group: "orders",
        label: gettext_noop("Archive an order 30 days after delivery"),
        description: gettext_noop("It leaves the lists and stays in search and reports."))

      Settings.define("commerce.orders.unpaid_days", :integer,
        default: 3, min: 1, max: 14, unit: gettext_noop("days"),
        group: "orders",
        label: gettext_noop("Cancel an unpaid order after"),
        description: gettext_noop("The buyer gets one reminder a day before."))

  `group:` is `"orders"`, `"stock"` or `"buyers"`. A definition with another group, or of another type, is not
  drawn here.

  A number is changed in a form of its own (`:save`), which refuses what is out of its limits, and a number
  somebody else changed meanwhile.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Settings, as: CoreSettings
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Settings
  alias MishkaCommerce.Store.Changes.SaveRule
  alias MishkaCommerceWeb.Parts.Store.RuleRow
  alias MishkaCommerceWeb.Templates.{Actions, Gallery}

  @groups ["orders", "stock", "buyers", "extend"]

  mishka_gervaz do
    table do
      identity do
        name :store_rules
        route "/admin/dashboard/commerce/settings"
        stream_name :store_rules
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

        column :label do
          label fn -> dgettext("mishka_gervaz", "Rule") end
        end
      end

      filters do
        filter :group, :text do
          visible false
          apply fn query, value, _state -> Ash.Query.set_argument(query, :group, value) end
        end
      end

      row_actions do
        action :change do
          type Actions.Opens
          event "rule_change"
          payload fn rule -> %{id: rule.id, window: "commerce-settings-rule"} end
          visible fn record, _state -> record.kind == :number end

          ui do
            label fn -> dgettext("mishka_gervaz", "Change") end
            icon "edit"
          end
        end

        action :switch do
          type Actions.Switch
          event "rule_switch"
          visible fn record, _state -> record.kind == :switch end
          payload &RuleRow.switch/1
        end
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

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Gallery
        template_options card: RuleRow, columns: 1, plain: true, gap: 4, row_label: :label
      end
    end

    form do
      identity do
        name :store_rule
      end

      source do
        actions do
          update :save
          read :read
        end

        access :create, false
      end

      fields do
        field :value, :number do
          required true

          ui do
            label fn -> dgettext("mishka_gervaz", "Number") end
          end
        end
      end

      hooks do
        on_error &MishkaCommerceWeb.FormTemplates.Meanwhile.on_error/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    read :read do
      description "The rules of the actor's store, from memory."
      primary? true
      argument :group, :string
      pagination offset?: true, required?: false, countable: false, default_limit: 50

      prepare fn query, %{actor: actor} ->
        rows =
          case actor && FormStore.of(query.tenant, actor) do
            {:ok, site_id} when is_binary(site_id) ->
              rows(Ash.Query.get_argument(query, :group), site_id)

            _no_store ->
              []
          end

        Ash.DataLayer.Simple.set_data(query, rows)
      end
    end

    update :save do
      description "Sets the number of a rule."
      primary? true
      require_atomic? false
      accept [:value]
      manual SaveRule
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    attribute :id, :string, primary_key?: true, allow_nil?: false, public?: true
    attribute :place, :integer, public?: true
    attribute :group, :string, public?: true
    attribute :kind, :atom, public?: true, constraints: [one_of: [:switch, :number]]
    attribute :label, :string, public?: true
    attribute :help, :string, public?: true
    attribute :on, :boolean, public?: true
    attribute :value, :integer, public?: true
    attribute :unit, :string, public?: true
    attribute :min, :integer, public?: true
    attribute :max, :integer, public?: true
  end

  @doc "The groups that have a rule, in the order of the page."
  @spec groups() :: [String.t()]
  def groups do
    held = MapSet.new(definitions(nil), & &1.group)
    Enum.filter(@groups, &(&1 in held))
  end

  @doc "The rules of one group, or of all with `nil`, as the store `site_id` has them."
  @spec rows(String.t() | nil, String.t()) :: [struct()]
  def rows(group, site_id) do
    group
    |> definitions()
    |> Enum.with_index()
    |> Enum.map(fn {definition, place} -> row(definition, place, site_id) end)
  end

  defp definitions(group) do
    Settings.listed()
    |> Enum.filter(
      &(&1.type in [:boolean, :integer] and &1.group in @groups and group in [nil, &1.group])
    )
    |> Enum.sort_by(&(&1.type == :integer))
  end

  defp row(%{key: key, type: type} = definition, place, site_id) do
    value = Settings.get(key, site_id)

    fields =
      case type do
        :boolean ->
          %{kind: :switch, on: value}

        :integer ->
          %{
            kind: :number,
            value: value,
            unit: CoreSettings.text(definition[:unit]),
            min: definition[:min],
            max: definition[:max]
          }
      end

    said = %{
      id: key,
      place: place,
      group: definition.group,
      label: CoreSettings.text(definition.label),
      help: CoreSettings.text(definition.description)
    }

    struct(__MODULE__, Map.merge(said, fields))
  end
end
