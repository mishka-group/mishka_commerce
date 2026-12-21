# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.StorePick do
  @moduledoc """
  "Which store?", asked of a master who looks at All stores on a page that is one store's, such as
  Settings: a mishka_gervaz form of one picker that searches the active sites by name. It is never
  saved. A pick is sent to the page as `{:store_picked, site_id}`, and the page keeps it as the
  master's pick (`MishkaCmsCore.Accounts.AdminSite.keep/2`), so every admin page follows.
  """

  use Ash.Resource, domain: MishkaCommerce, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  require Ash.Query

  mishka_gervaz do
    form do
      identity do
        name :store_pick
      end

      source do
        actions do
          create :choose
          read :read
        end

        access :update, false
      end

      fields do
        field :site_id, :relation do
          resource MishkaCmsCore.Runtime.Site
          display_field :name
          search_field :name
          mode :search
          load &MishkaCommerce.Store.StorePick.sites/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Store") end
            placeholder fn -> dgettext("mishka_gervaz", "Search the stores by name") end
            empty_text fn -> dgettext("mishka_gervaz", "No store matches") end
          end
        end
      end

      hooks do
        on_validate &MishkaCommerce.Store.StorePick.picked/2
      end

      presentation do
        ui_adapter MishkaCmsCoreWeb.UIAdapters.Admin
      end
    end
  end

  actions do
    defaults [:read]

    create :choose do
      description "The store picked. Nothing is saved."
      accept [:site_id]
      manual fn changeset, _context -> Ash.Changeset.apply_attributes(changeset) end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :site_id, :uuid, public?: true
  end

  @doc "The sites the picker offers: the active ones, by name."
  @spec sites(Ash.Query.t(), map()) :: Ash.Query.t()
  def sites(query, _state),
    do: query |> Ash.Query.filter(active == true) |> Ash.Query.sort(name: :asc, id: :asc)

  @doc "The form's `on_validate` hook: tells the page which store was picked. The params stay as they are."
  @spec picked(map(), map()) :: map()
  def picked(
        %{"_target" => ["form", "site_id"], "form" => %{"site_id" => site_id}} = params,
        _state
      )
      when is_binary(site_id) and site_id not in ["", "__nil__"] do
    send(self(), {:store_picked, site_id})
    params
  end

  def picked(params, _state), do: params
end
