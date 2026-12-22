# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.CountryRow do
  @moduledoc """
  Every country as the page of one zone shows it: in this zone, in another one, or in none. It has no table: a row is a
  country of `MishkaCommerceWeb.FieldTypes.Countries` with the zone it is in now (`MishkaCommerce.Delivery.held/1`).

  The countries of the zone come first, then by their name in the reader's language.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias Ash.DataLayer.Simple
  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.Places
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerceWeb.FieldTypes.Countries
  alias MishkaCommerceWeb.Parts.Delivery.CountryCard

  mishka_gervaz do
    table do
      identity do
        name :commerce_zone_countries
        route "/admin/dashboard/commerce/shipping/zones"
        stream_name :commerce_zone_countries
      end

      source do
        read_in_process true

        actions do
          read :read
          get :read
          destroy :read
        end
      end

      row do
        event "zone_country"
        payload &CountryCard.press/1
      end

      columns do
        default_sort place: :asc

        column :name do
          label fn -> dgettext("mishka_gervaz", "Country") end
        end
      end

      filters do
        filter :zone_id, :text do
          visible false
          apply fn query, value, _state -> Ash.Query.set_argument(query, :zone_id, value) end
        end

        filter :region, :tabs do
          options &CountryCard.regions/0
          include_all dgettext_noop("mishka_gervaz", "All")
          apply fn query, value, _state -> Ash.Query.set_argument(query, :region, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Part of the world") end
          end
        end

        filter :q, :text do
          apply fn query, value, _state -> Ash.Query.set_argument(query, :q, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end
            placeholder fn -> dgettext("mishka_gervaz", "Search a country…") end
          end
        end
      end

      pagination do
        type :load_more
        page_size 12
        max_page_size 60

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

      empty_state message: dgettext_noop("mishka_gervaz", "No country fits"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No country fits"),
                  icon: "globe"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Gallery

        template_options testid: "commerce-zone-countries",
                         card: CountryCard,
                         entry: {CountryCard, :entry},
                         row_label: {CountryCard, :label},
                         card_width: 170,
                         gap: 8,
                         plain: true,
                         more: &CountryCard.more/0
      end
    end
  end

  actions do
    read :read do
      description "Every country, with the zone of the actor's store it is in."
      primary? true
      argument :zone_id, :string
      argument :region, :string
      argument :q, :string, constraints: [max_length: 80]
      pagination offset?: true, required?: false, countable: false, default_limit: 12

      prepare fn query, %{actor: actor} ->
        asked = &Ash.Query.get_argument(query, &1)

        case actor && FormStore.of(query.tenant, actor) do
          {:ok, site_id} when is_binary(site_id) ->
            Simple.set_data(query, rows(site_id, asked.(:zone_id), asked.(:region), asked.(:q)))

          _no_store ->
            Simple.set_data(query, [])
        end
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
    attribute :home, :boolean, public?: true
    attribute :inside, :boolean, public?: true
    attribute :zone_name, :string, public?: true
  end

  defp rows(site_id, zone_id, region, search) do
    held = Delivery.held(site_id)
    home = Delivery.home(site_id)

    [Places.rest() | Countries.codes()]
    |> Enum.filter(&Countries.in_region?(&1, region || "all"))
    |> Enum.map(&row(&1, held[&1], zone_id, home))
    |> Enum.filter(&Countries.found?(&1.id, &1.name, search || ""))
    |> Localized.sort_by(& &1.name)
    |> Enum.sort_by(&{not &1.inside, not &1.home, &1.id != Places.rest()})
    |> Enum.with_index(&%{&1 | place: &2})
  end

  defp row(code, zone, zone_id, home) do
    struct!(__MODULE__,
      id: code,
      name: Countries.name(code),
      home: code == home,
      inside: match?(%{id: ^zone_id}, zone),
      zone_name: zone && zone.name
    )
  end
end
