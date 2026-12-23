# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.EmailRow do
  @moduledoc """
  The emails of a store on the page Emails, under their headings: a list with no table, made of what there is
  (`MishkaCommerce.Mail.Kind`), what the store changed (`MishkaCommerce.Mail.EmailTemplate`) and what went in 30 days
  (`MishkaCommerce.Mail.Sent`).
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Mail.{Kind, Sent, Templates}
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerceWeb.Parts.Emails.Cells
  alias MishkaCommerceWeb.Templates.{Actions, GroupedList}

  mishka_gervaz do
    table do
      identity do
        name :commerce_emails
        route "/admin/dashboard/commerce/emails"
        stream_name :commerce_emails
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
          label fn -> dgettext("mishka_gervaz", "Email") end
          static true
          requires [:id, :name, :goes, :icon, :on, :plugin, :missing, :place]
          render &Cells.email/1

          ui do
            width "minmax(0,1fr)"
            extra %{phone: :title}
          end
        end

        column :sent do
          label fn -> dgettext("mishka_gervaz", "30 days") end
          static true
          requires [:sent, :on, :later]
          render &Cells.sent/1

          ui do
            width "70px"
            align :right
            extra %{phone: :pill}
          end
        end

        column :opened do
          label fn -> dgettext("mishka_gervaz", "Opened") end
          static true
          requires [:opened, :on]
          render &Cells.opened/1

          ui do
            width "70px"
            align :right
            extra %{phone: :pill}
          end
        end
      end

      filters do
        filter :show, :select do
          options &Cells.show_options/0
          apply fn query, value, _state -> Ash.Query.set_argument(query, :show, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Show") end
            prompt dgettext_noop("mishka_gervaz", "All")
          end
        end
      end

      row_actions do
        actions_layout do
          width "46px"
        end

        action :switch do
          type Actions.Switch
          payload &Cells.switch/1
        end
      end

      pagination do
        type :load_more
        page_size 100

        ui do
          show_total false
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No email is like that"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No email is like that")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template GroupedList
        keep_loaded_records true
        template_options group: {Cells, :group}, min_width: 460, testid: "commerce-emails-list"
      end
    end
  end

  actions do
    read :read do
      description "The emails of the actor's store."
      primary? true
      argument :show, :string
      pagination offset?: true, required?: false, countable: false, default_limit: 100
      prepare fn query, %{actor: actor} -> FormStore.fill(query, actor, &rows/2) end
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
    attribute :goes, :string, public?: true
    attribute :icon, :string, public?: true
    attribute :group, :string, public?: true
    attribute :plugin, :string, public?: true
    attribute :on, :boolean, public?: true
    attribute :later, :boolean, public?: true
    attribute :sent, :integer, public?: true
    attribute :opened, :float, public?: true
    attribute :missing, {:array, :string}, public?: true, default: []
  end

  @doc "The emails of the store, with how many went."
  @spec of(String.t()) :: [struct()]
  def of(site_id) do
    kinds = Kind.all(site_id)
    changed = Templates.all(site_id)
    languages = ShopLanguages.shown(site_id)
    numbers = Sent.numbers(kinds, site_id)

    for {kind, place} <- Enum.with_index(kinds) do
      template = changed[kind.key]
      count = numbers.of[kind.key]

      struct!(__MODULE__, %{
        id: kind.key,
        place: place,
        name: Cells.words(kind.label),
        goes: Cells.words(kind.goes),
        icon: kind.icon,
        group: kind.group,
        plugin: kind.plugin && kind.plugin.info().label,
        on: Templates.on?(kind, template),
        later: kind.later,
        sent: (count && count.sent) || 0,
        opened: if(numbers.opens?, do: Sent.share(count)),
        missing: Enum.reject(languages, &Templates.written(kind, template, &1, site_id))
      })
    end
  end

  defp rows(query, opts) do
    show = Ash.Query.get_argument(query, :show)
    Enum.filter(of(opts[:tenant]), &shown?(&1, show))
  end

  defp shown?(%{missing: missing}, "missing"), do: missing != []
  defp shown?(%{on: on?}, "off"), do: not on?
  defp shown?(_row, _all), do: true
end
