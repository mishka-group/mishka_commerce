# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.SavedView do
  @moduledoc """
  The filters of a list, kept under a name by a person, as one press above the list
  (`MishkaCommerceWeb.Shared.SavedViews`). It keeps the choice, not the rows: pressed, it shows what
  fits at that moment.

  `page` is the list it belongs to (`"orders"`), `filters` the values of the list's filter form as
  the form sends them, `sort` the column and the way (`%{"column" => "placed_at", "order" => "desc"}`).

  ## Who sees it

  `scope` is `:mine`, seen by nobody but the person who kept it, a master included, or `:store`, seen by
  every admin of the store. Anybody who may open a page of the shop may keep one, whatever area the page
  is of, so this resource brings its own policies and not an area's fragment. The person who kept a
  view takes it away; one of the whole store, somebody who may change the store's settings too.

  A master on All stores keeps views for that look of the list: such a row has no store (`site_id` is
  nothing) and only masters see it. Its actions are the `:master_...` twins; a master who picked a
  store uses the store's.

  ## Real time

  A view kept or taken away is told on the `views` topic (`MishkaCommerce.Topics`), so the other
  admins' lists show it at once.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    notifiers: [Ash.Notifier.PubSub],
    extensions: [GuardedStruct.AshResource, MishkaGervaz.Resource]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Resources.Checks.{AdminAction, Master}

  @kept [:page, :name, :scope, :filters, :sort]
  @settings ["admin:dashboard:commerce:settings", "admin:api:commerce:settings"]

  postgres do
    table "mishka_commerce_saved_views"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :user, on_delete: :delete
    end
  end

  guardedstruct do
    auto_wire true

    field :page, :string, derives: "sanitize(trim) validate(string, regex=^[a-z_]{2,40}$)"

    field :name, :string,
      derives: "sanitize(trim, squish) validate(string, not_empty_string, max_len=32)"

    dynamic_field :filters,
      validator: {__MODULE__, :choice},
      doc: "The values of the list's filter form, as the form sends them."

    dynamic_field :sort,
      validator: {__MODULE__, :choice},
      doc: "The column the list is sorted by, and the way."
  end

  mishka_gervaz do
    form do
      identity do
        name :saved_view
      end

      source do
        actions do
          create {:master_save, :save}
          update :save
          read :read
        end

        access :update, false
      end

      fields do
        field :name, :text do
          required true
          max_length 32

          ui do
            label fn -> dgettext("mishka_gervaz", "Name") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as: paid by card, this week") end
          end
        end

        field :scope, :choice_cards do
          options &MishkaCommerce.Store.SavedView.scope_options/1
          default :mine

          ui do
            label fn -> dgettext("mishka_gervaz", "Who sees it") end
          end
        end
      end

      hooks do
        before_save &MishkaCommerce.Store.SavedView.with_choice/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    read :read do
      description "The store's views the person may see: their own and the store's."
      primary? true
      pagination keyset?: true, required?: false
    end

    read :of_page do
      description "The views of one list, in the order they were kept."
      argument :page, :string, allow_nil?: false
      filter expr(page == ^arg(:page))
      prepare build(sort: [inserted_at: :asc, id: :asc])
      validate {TenantContext, require_master: false}
    end

    read :master_read do
      description "Every store's views, for a master, without the ones other people keep to themselves."
      multitenancy :bypass
      pagination offset?: true, keyset?: true, required?: false, countable: true
      validate {TenantContext, require_master: true}
    end

    read :master_of_page do
      description "The views of one list a master keeps for All stores."
      multitenancy :bypass
      argument :page, :string, allow_nil?: false
      filter expr(page == ^arg(:page) and is_nil(site_id))
      prepare build(sort: [inserted_at: :asc, id: :asc])
      validate {TenantContext, require_master: true}
    end

    create :save do
      description "Keeps the filters of a list for the person, or for every admin of the store."
      primary? true
      accept @kept
      validate {TenantContext, require_master: false}
      change relate_actor(:user)
    end

    create :master_save do
      description "Keeps the filters of a list as a master looks at All stores."
      multitenancy :bypass
      accept @kept
      validate {TenantContext, require_master: true}
      change relate_actor(:user)
    end

    destroy :remove do
      description "Takes a view of the store away. The rows it showed stay."
      primary? true
      validate {TenantContext, require_master: false}
    end

    destroy :master_remove do
      description "Takes a view of All stores away."
      multitenancy :bypass
      validate {TenantContext, require_master: true}
    end
  end

  policies do
    policy AdminAction do
      authorize_if {AccessPermissions, permissions: [{:under, "admin:dashboard:commerce"}]}
    end

    policy AdminAction do
      authorize_if Master
      authorize_if expr(site_id == ^actor(:site_id))
    end

    policy action_type(:read) do
      authorize_if expr(scope == :store or user_id == ^actor(:id))
    end

    policy action_type(:destroy) do
      authorize_if expr(user_id == ^actor(:id))
      forbid_unless expr(scope == :store)
      authorize_if {AccessPermissions, permissions: @settings}
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "views", "created"]
    publish_all :destroy, ["area", "views", "deleted"]
  end

  multitenancy do
    strategy :attribute
    attribute :site_id
    global? false
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :page, :string do
      allow_nil? false
      public? true
      description "The list it belongs to, such as `orders`."
    end

    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 32
    end

    attribute :scope, :atom do
      allow_nil? false
      default :mine
      public? true
      constraints one_of: [:mine, :store]
    end

    attribute :filters, :map, allow_nil?: false, default: %{}, public?: true
    attribute :sort, :map, allow_nil?: false, default: %{}, public?: true

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    belongs_to :site, MishkaCmsCore.Runtime.Site do
      domain MishkaCmsCore.Runtime
    end

    belongs_to :user, User do
      domain MishkaCmsCore.Accounts
      allow_nil? false
    end
  end

  identities do
    identity :one_name_a_person, [:site_id, :page, :user_id, :name] do
      nils_distinct? false
      message "is the name of a view you have already"
    end
  end

  @doc "The choices of who sees the view, in the words of the look the form is opened in."
  @spec scope_options(map()) :: [keyword()]
  def scope_options(state) do
    [
      [
        label: dgettext("mishka_gervaz", "Only me"),
        value: :mine,
        description: dgettext("mishka_gervaz", "A view of your own")
      ],
      [
        label: everyone(state),
        value: :store,
        description: dgettext("mishka_gervaz", "Everyone gets it in this list")
      ]
    ]
  end

  defp everyone(%{current_user: %{site_id: nil}}),
    do: dgettext("mishka_gervaz", "Every master of the install")

  defp everyone(_state), do: dgettext("mishka_gervaz", "Every admin of this store")

  @doc """
  The `validator:` of `filters` and `sort`: what a filter form sends, so at most 40 values under names of plain
  letters, each a text, a list or a pair of texts, 4,000 characters together. A list reads the values through its own
  filters again, so a name it does not know is left out there.
  """
  @spec choice(atom(), term()) :: {:ok, atom(), map()} | {:error, atom(), String.t()}
  def choice(field, values) do
    if small?(values),
      do: {:ok, field, values},
      else: {:error, field, dgettext_noop("errors", "is not a choice of filters")}
  end

  defp small?(values) when is_map(values) and map_size(values) <= 40,
    do: Enum.all?(values, &named?/1) and byte_size(Jason.encode!(values)) <= 4_000

  defp small?(_values), do: false

  defp named?({name, value}), do: to_string(name) =~ ~r/^[a-z][a-z0-9_]{0,59}$/ and value?(value)

  defp value?(value) when is_binary(value), do: true
  defp value?(values) when is_list(values), do: Enum.all?(values, &is_binary/1)
  defp value?(%{} = pair), do: Enum.all?(pair, fn {_name, value} -> is_binary(value) end)
  defp value?(_other), do: false

  @doc """
  The form's `before_save` hook: the list and its filters are the ones the page opened the form with
  (its `defaults`), beside the name and the choice a person makes.
  """
  @spec with_choice(map(), map()) :: map()
  def with_choice(%{"form" => values} = params, %{defaults: defaults}) when is_map(defaults) do
    kept = Map.new([:page, :filters, :sort], &{to_string(&1), Map.get(defaults, &1)})
    %{params | "form" => values |> Map.take(["name", "scope"]) |> Map.merge(kept)}
  end
end
