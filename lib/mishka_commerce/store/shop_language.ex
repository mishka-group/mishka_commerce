# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.ShopLanguage do
  @moduledoc """
  The languages of a shop as cards: which are shown, where each has its address, and how much is written in it. It has no
  table: a row is a language of the site (`MishkaCommerce.Store.Helpers.ShopLanguages`) with its counts
  (`MishkaCommerce.Store.Helpers.ShopTexts`).
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Store.Helpers.{ShopLanguages, ShopTexts}
  alias MishkaCommerceWeb.Parts.Store.LanguageCard
  alias MishkaCommerceWeb.Templates.{Actions, Gallery}

  mishka_gervaz do
    table do
      identity do
        name :shop_languages
        route "/admin/dashboard/commerce/languages"
        stream_name :shop_languages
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
          label fn -> dgettext("mishka_gervaz", "Language") end
        end
      end

      row_actions do
        action :switch do
          type Actions.Switch
          event "language_switch"
          visible fn language, _state -> not language.main end
          payload &LanguageCard.switch/1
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
        template_options card: LanguageCard, card_width: 280
      end
    end
  end

  actions do
    read :read do
      description "The languages of the actor's store."
      primary? true
      pagination offset?: true, required?: false, countable: false, default_limit: 50

      prepare fn query, %{actor: actor} ->
        rows =
          case actor && FormStore.of(query.tenant, actor) do
            {:ok, site_id} when is_binary(site_id) -> rows(site_id)
            _no_store -> []
          end

        Ash.DataLayer.Simple.set_data(query, rows)
      end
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
    attribute :main, :boolean, public?: true
    attribute :shown, :boolean, public?: true
    attribute :direction, :string, public?: true
    attribute :prefix, :string, public?: true
    attribute :parts, :term, public?: true
  end

  @doc "Every language of the site, the main one first."
  @spec rows(String.t()) :: [struct()]
  def rows(site_id) do
    [main | _others] = languages = Languages.site(site_id)
    shown = ShopLanguages.shown(site_id)
    counts = ShopTexts.counts(site_id, languages)
    every? = Languages.url_mode(site_id) == "prefix_all"

    for {code, place} <- Enum.with_index(languages) do
      struct!(__MODULE__,
        id: code,
        place: place,
        name: Languages.name(code),
        main: code == main,
        shown: code in shown,
        direction: Languages.direction(code),
        prefix: if(code != main or every?, do: "/" <> Languages.segment(code)),
        parts: Map.fetch!(counts, code)
      )
    end
  end
end
