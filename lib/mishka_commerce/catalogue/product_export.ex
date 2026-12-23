# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.ProductExport do
  @moduledoc """
  The products as a CSV file, one line for each variant, read as the person who asks and a part at a
  time:

      ProductExport.stream(%{filters: %{"state" => "low"}, columns: ["name", "sku"]}, actor: admin, tenant: site_id)

  `:filters` mean what they mean on the page (`MishkaCommerce.Catalogue.ProductList`), `:ids` are the ticked products, and
  `:columns` some of `columns/0`. A value the person may not read is an empty cell. A cell that a spreadsheet would run as a
  formula starts with an apostrophe.

  TODO: lane 8.1 makes every export an `Io.Run`, with Excel, JSON and a run in the background; this becomes its source.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Catalogue.{ProductList, Variant}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Money

  @columns ~w(id name status type sku options price price_before cost on_shelf to_sell barcode weight_grams icon color option_looks)
  @filters [:state, :type, :collection, :q, :mark]
  @batch 200

  @typedoc "What is asked for."
  @type wanted :: %{
          optional(:filters) => %{String.t() => String.t()},
          optional(:ids) => [String.t()] | nil,
          optional(:columns) => [String.t()] | nil
        }

  @doc "The words and the name of each column a file may have."
  @spec columns() :: [{String.t(), String.t()}]
  def columns, do: Enum.map(@columns, &{label(&1), &1})

  @doc "The lines of the file, its head first. Raises `Ash.Error.Forbidden` for who may not read the products."
  @spec stream(wanted(), keyword()) :: Enumerable.t()
  def stream(wanted, opts) do
    site_id = opts[:tenant]
    columns = Enum.filter(@columns, &(&1 in (wanted[:columns] || @columns)))

    rows =
      wanted
      |> query(site_id)
      |> Reader.over(site_id)
      |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, opts)
      |> Ash.stream!(batch_size: @batch)
      |> Stream.map(fn variant -> line(Enum.map(columns, &value(&1, variant))) end)

    Stream.concat(
      [[0xFEFF], line(columns)] |> :unicode.characters_to_binary() |> List.wrap(),
      rows
    )
  end

  defp query(wanted, site_id) do
    filters = Map.get(wanted, :filters, %{})
    values = Map.new(@filters, &{&1, filters[to_string(&1)]})

    @filters
    |> Enum.reduce(Ash.Query.new(Variant), &ProductList.narrow(&2, &1, values[&1], site_id))
    |> ticked(wanted[:ids])
    |> ProductList.shown(values)
    |> Ash.Query.sort(product_id: :desc, position: :asc)
    |> Ash.Query.load([:listed, product: [:type, :icon, :color, options: [:name, :looks]]])
  end

  defp ticked(query, nil), do: query
  defp ticked(query, ids), do: Ash.Query.filter(query, product_id in ^ids)

  defp value("id", variant), do: variant.product_id
  defp value("name", %{listed: listed}), do: listed.product
  defp value("status", %{listed: listed}), do: listed.status
  defp value("type", %{product: product}), do: product.type
  defp value("sku", variant), do: variant.sku
  defp value("options", %{listed: listed}), do: listed.label
  defp value("price", %{listed: listed}), do: typed(listed.price)
  defp value("price_before", %{listed: listed}), do: typed(listed.before)

  defp value("cost", %{cost_minor: minor, listed: %{currency: currency}})
       when is_integer(minor) and is_binary(currency),
       do: typed(%Money{minor: minor, currency: currency})

  defp value("cost", _hidden_or_none), do: nil
  defp value("on_shelf", %{listed: %{counted?: true, set?: false} = listed}), do: listed.on_shelf
  defp value("on_shelf", _not_counted), do: nil
  defp value("to_sell", %{listed: %{counted?: true} = listed}), do: listed.to_sell
  defp value("to_sell", _not_counted), do: nil
  defp value("barcode", variant), do: variant.barcode
  defp value("weight_grams", variant), do: variant.weight_grams

  defp value("icon", %{product: product}), do: product.icon
  defp value("color", %{product: product}), do: product.color

  defp value("option_looks", %{product: %{options: options}, option_values: values}) do
    Enum.find_value(options, fn %{name: name, looks: looks} ->
      get_in(looks, [Access.key(values[name], %{}), "color"])
    end)
  end

  defp typed(nil), do: nil

  defp typed(%Money{currency: currency} = money),
    do:
      money
      |> Money.amount()
      |> Decimal.round(Money.digits(currency))
      |> Decimal.to_string(:normal)

  defp line(values), do: Enum.map_join(values, ",", &cell/1) <> "\r\n"

  defp cell(nil), do: ""
  defp cell(value) when is_integer(value), do: Integer.to_string(value)

  defp cell(value) do
    text = value |> to_string() |> plain()
    if text =~ ~r/[",\r\n]/, do: ~s("#{String.replace(text, ~s("), ~s(""))}"), else: text
  end

  defp plain(<<first, _rest::binary>> = text) when first in [?=, ?+, ?-, ?@, ?\t, ?\r],
    do: "'" <> text

  defp plain(text), do: text

  defp label("id"), do: gettext("Id")
  defp label("name"), do: gettext("Name")
  defp label("status"), do: gettext("Status")
  defp label("type"), do: gettext("Type")
  defp label("sku"), do: gettext("SKU")
  defp label("options"), do: gettext("Options")
  defp label("price"), do: gettext("Price")
  defp label("price_before"), do: gettext("Price before")
  defp label("cost"), do: gettext("Cost")
  defp label("on_shelf"), do: gettext("On the shelf")
  defp label("to_sell"), do: gettext("To sell")
  defp label("barcode"), do: gettext("Barcode")
  defp label("weight_grams"), do: gettext("Weight in grams")
  defp label("icon"), do: gettext("Icon")
  defp label("color"), do: gettext("Colour")
  defp label("option_looks"), do: gettext("Colour of the option")
end
