# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Pieces.Product do
  @moduledoc "Sample products: Rows, Gallery with ProductCard, and EditGrid, switched between."

  use Ash.Resource,
    domain: MishkaCommerceWeb.Pieces.Domain,
    fragments: [MishkaCommerceWeb.Pieces.Sample],
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  alias MishkaCommerceWeb.Pieces.Samples
  alias MishkaCommerceWeb.Templates.{Cards, Columns, EditGrid, Gallery, Rows}

  mishka_gervaz do
    table do
      identity do
        name :sample_products
        route "/admin/dashboard/commerce-pieces"
        stream_name :sample_products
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
        default_sort name: :asc

        column :name do
          sortable true
          label "Product"

          ui do
            type Columns.Product
            width "minmax(220px,1.6fr)"
            extra %{sub: :line, swatch: :swatch, icon: :icon, phone: :title}
          end
        end

        column :state do
          label "Status"

          ui do
            type Columns.StatePill
            width "110px"
            extra %{kind: :product, phone: :pill, edit: {__MODULE__, :state_cell}}
          end
        end

        column :price do
          label "Price"

          ui do
            type Columns.Money
            width "110px"
            align :right
            extra %{phone: :aside, edit: {__MODULE__, :price_cell}}
          end
        end

        column :on_shelf do
          sortable true
          label "On the shelf"

          ui do
            width "110px"
            align :right
            extra %{edit: {__MODULE__, :shelf_cell}}
          end
        end

        column :sold do
          static true
          label "Sold"

          ui do
            type Columns.Spark
            width "90px"
          end
        end
      end

      filters do
        filter :state, :tabs do
          options [{"Live", "live"}, {"Draft", "draft"}, {"Hidden", "hidden"}]
          include_all "Every product"
          counts &__MODULE__.counts/1
          apply fn query, value, _state -> Ash.Query.set_argument(query, :state, value) end

          ui do
            label "Status"
          end
        end

        filter :q, :text do
          apply fn query, value, _state -> Ash.Query.set_argument(query, :q, value) end

          ui do
            label "Search"
            placeholder "Search by name or SKU"
          end
        end

        filter :look, :text do
          visible false
          apply fn query, value, _state -> Ash.Query.set_argument(query, :look, value) end
        end
      end

      bulk_actions do
        action :put_live do
          event :put_live

          ui do
            label "Put live"
            icon "hero-eye"
          end
        end

        action :hide do
          event :hide
          confirm title: "Hide the picked products?", confirm_label: "Hide them"

          ui do
            label "Hide"
            extra %{tone: :danger}
          end
        end
      end

      row_actions do
        action :edit_cells do
          type :event
          event "edit_cells"
        end

        action :switch do
          type MishkaCommerceWeb.Templates.Actions.Switch

          payload fn record ->
            %{id: record.id, on: record.state == :live, label: "#{record.name} is live"}
          end
        end
      end

      pagination do
        type :load_more
        page_size 8

        ui do
          show_total false
        end
      end

      empty_state message: "No product yet",
                  filtered_message: "No product fits",
                  action_label: "Add a product",
                  action_path: "/admin/dashboard/commerce-pieces/tables"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCmsCoreWeb.UIAdapters.Admin
        template Rows
        switchable_templates [Rows, Gallery, EditGrid]
        keep_loaded_records true

        template_options dense: true,
                         surface: true,
                         empty_text: "Add your first product, or bring many in from a file.",
                         more: "Show more products",
                         edit_template: :commerce_edit_grid,
                         card: Cards.ProductCard,
                         card_width: 214,
                         entry: {__MODULE__, :card},
                         save: {__MODULE__, :save},
                         columns_place: "commerce:products:columns",
                         filters_place: "commerce:products:filters"
      end
    end
  end

  actions do
    read :read do
      primary? true
      argument :look, :string
      argument :state, :string
      argument :q, :string
      pagination offset?: true, countable: false, required?: false, default_limit: 8

      prepare fn query, _context ->
        Samples.answer(query, __MODULE__, :products, &__MODULE__.fits?/2)
      end
    end
  end

  attributes do
    attribute :sku, :string, public?: true
    attribute :line, :string, public?: true
    attribute :icon, :string, public?: true
    attribute :swatch, :string, public?: true
    attribute :state, :atom, public?: true
    attribute :price, :term, public?: true
    attribute :on_shelf, :integer, public?: true
    attribute :sold, {:array, :integer}, public?: true
    attribute :store, :string, public?: true
  end

  @doc false
  def fits?(row, query) do
    state = Ash.Query.get_argument(query, :state)
    words = query |> Ash.Query.get_argument(:q) |> to_string() |> String.downcase()

    state in [nil, "", to_string(row.state)] and
      String.contains?(String.downcase(row.name <> row.sku), words)
  end

  @doc false
  def counts(_query) do
    :products
    |> Samples.rows()
    |> Enum.frequencies_by(&to_string(&1.state))
    |> Map.put("", length(Samples.rows(:products)))
  end

  @doc false
  def card(record, _state) do
    record
    |> Map.take([:name, :icon, :swatch, :state, :price])
    |> Map.merge(%{
      sub: record.line,
      stock: "#{record.on_shelf} on the shelf",
      stock_state: stock(record.on_shelf)
    })
  end

  defp stock(0), do: :sold_out
  defp stock(few) when few < 5, do: :low
  defp stock(_many), do: :in_stock

  @doc false
  def state_cell(_record, _state),
    do: %{type: :select, options: [{"Live", "live"}, {"Draft", "draft"}, {"Hidden", "hidden"}]}

  @doc false
  def price_cell(record, _state),
    do: %{type: :number, min: 0, step: "0.01", value: MishkaCommerce.Money.amount(record.price)}

  @doc false
  def shelf_cell(_record, _state), do: %{type: :number, min: 0, step: 1}

  @doc false
  def save(edits, _state) do
    for %{record: %{id: id}, changes: changes} <- edits,
        errors = Enum.reduce(changes, %{}, &save_cell(id, &1, &2)),
        errors != %{},
        into: %{},
        do: {id, errors}
  end

  defp save_cell(id, {"on_shelf", value}, errors) do
    case Integer.parse(value) do
      {number, ""} when number >= 0 ->
        Samples.change(:products, id, %{on_shelf: number})
        errors

      _other ->
        Map.put(errors, "on_shelf", "Write a whole number")
    end
  end

  defp save_cell(id, {"state", value}, errors) when value in ["live", "draft", "hidden"] do
    Samples.change(:products, id, %{state: String.to_existing_atom(value)})
    errors
  end

  defp save_cell(id, {"price", value}, errors) do
    case Decimal.parse(value) do
      {amount, ""} ->
        minor = amount |> Decimal.mult(100) |> Decimal.round(0) |> Decimal.to_integer()
        Samples.change(:products, id, %{price: Samples.money(minor)})
        errors

      _other ->
        Map.put(errors, "price", "Write an amount, such as 8.40")
    end
  end
end
