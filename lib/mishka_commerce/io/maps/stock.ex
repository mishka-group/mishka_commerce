# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Maps.Stock do
  @moduledoc """
  What is on the shelf, a row for each variant in each place of the store. The number of `on_shelf` is what was counted there: the run
  sets it as a person does on the Stock page, so the log of the stock says who and when, and a count that is the same writes nothing.

  No variant is made here. A row is found by its SKU, or by the id of the variant, and a row with no place means the first one.
  """

  @behaviour MishkaCommerce.Io.Mapping

  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCommerce.Io.Mapping, only: [column: 2, column: 3]

  require Ash.Query

  alias MishkaCommerce.Io.{Cells, Same, Wrong}
  alias MishkaCommerce.Stock.Shelf

  @load [:name, :by_place, :to_sell, :coming, :is_set, :held]

  @impl true
  def key, do: "stock"

  @impl true
  def label, do: gettext("Stock")

  @impl true
  def permissions, do: ["admin:dashboard:commerce:stock", "admin:api:commerce:stock"]

  @impl true
  def find_by, do: [{gettext("SKU"), "sku"}]

  @impl true
  def columns(_site_id) do
    [
      column("id", gettext("Id")),
      column("sku", gettext("SKU")),
      column("name", gettext("Name"), :read_only),
      column("options", gettext("Options"), :read_only),
      column("place", gettext("Place")),
      column("on_shelf", gettext("On the shelf"), :number),
      column("held", gettext("Held for orders"), :read_only),
      column("low_from", gettext("Low from"), :number),
      column("to_sell", gettext("To sell"), :read_only),
      column("coming", gettext("On the way"), :read_only),
      column("barcode", gettext("Barcode"), :read_only)
    ]
  end

  @impl true
  def query(%{opts: opts}),
    do: Shelf |> Ash.Query.for_read(:list, %{}, opts) |> Ash.Query.load(@load)

  @impl true
  def rows(shelves, _scope), do: Enum.map(shelves, &of_shelf/1)

  defp of_shelf(%{by_place: places} = shelf) do
    whole = %{
      "id" => shelf.id,
      "sku" => shelf.sku,
      "name" => shelf.name,
      "options" => options(shelf.option_values),
      "low_from" => shelf.low_from,
      "to_sell" => shelf.to_sell,
      "coming" => shelf.coming,
      "barcode" => shelf.barcode
    }

    if shelf.is_set or places in [nil, []],
      do: [whole],
      else: Enum.map(places, &Map.merge(whole, there(&1)))
  end

  defp there(%{name: name, free: free, held: held}),
    do: %{"place" => name, "on_shelf" => free + held, "held" => held}

  defp options(values) when values in [nil, %{}], do: nil
  defp options(values), do: Enum.map_join(values, " / ", &elem(&1, 1))

  @impl true
  def find([%{line: line, cells: cells}], %{run: %{find_by: by}} = scope) do
    case Enum.find_value(Enum.uniq([by, "id", "sku"]), &by(&1, cells, scope)) do
      nil ->
        {:error,
         [
           {line, "sku",
            gettext(
              "The store counts no variant with this SKU or id. Bring the products in first."
            )}
         ]}

      shelf ->
        {:ok, shelf}
    end
  end

  defp by("id", %{"id" => id}, scope),
    do: if(id = Cells.id(id), do: one(Ash.Query.filter(Shelf, id == ^id), scope))

  defp by("sku", %{"sku" => sku}, scope) do
    case String.trim(sku) do
      "" -> nil
      sku -> one(Ash.Query.filter(Shelf, sku == ^sku), scope)
    end
  end

  defp by(_column, _cells, _scope), do: nil

  defp one(query, %{opts: opts}),
    do:
      query
      |> Ash.Query.for_read(:list, %{}, opts)
      |> Ash.Query.load(@load)
      |> Ash.Query.limit(1)
      |> Ash.read_one!()

  @impl true
  def write([%{line: line, cells: cells}] = rows, shelf, %{opts: opts} = scope) do
    with {:ok, place} <- place(cells, shelf, line),
         shown = shown(shelf, place),
         said =
           cells
           |> Same.changed(shown, columns(scope.site_id))
           |> Map.drop(["id", "sku", "place"]),
         {:ok, attrs} <-
           Cells.read(said, line, [{"on_shelf", :units, :whole}, {"low_from", :low_from, :whole}]),
         :ok <- counted(attrs, place, shelf, rows, opts),
         :ok <- low(attrs, shelf, rows, opts) do
      {:ok, if(Enum.any?(attrs, fn {_name, value} -> value end), do: :done, else: :same)}
    end
  end

  defp place(_cells, %{is_set: true}, _line), do: {:ok, nil}

  defp place(cells, %{by_place: places}, line) do
    wanted = String.trim(cells["place"] || "")

    case Enum.find(places, &(wanted == "" or String.downcase(&1.name) == String.downcase(wanted))) do
      nil ->
        {:error,
         [
           {line, "place",
            gettext("The store has no place that is called “{$name}”.", name: wanted)}
         ]}

      place ->
        {:ok, place}
    end
  end

  defp shown(shelf, nil), do: %{"low_from" => shelf.low_from}
  defp shown(shelf, place), do: Map.put(there(place), "low_from", shelf.low_from)

  defp counted(%{units: units}, %{held: held}, _shelf, [%{line: line}], _opts)
       when is_integer(units) and units < held do
    {:error,
     [
       {line, "on_shelf",
        gettext("{$count} of them are held for orders, so there cannot be fewer.", count: held)}
     ]}
  end

  defp counted(%{units: units}, %{id: id}, shelf, rows, opts) when is_integer(units) do
    given = %{
      way: :set,
      units: units,
      kind: :counted,
      location_id: id,
      note: gettext("From a file")
    }

    shelf |> MishkaCommerce.change_stock(given, opts) |> done(rows)
  end

  defp counted(%{units: units}, nil, _shelf, [%{line: line}], _opts) when is_integer(units),
    do: {:error, [{line, "on_shelf", gettext("A set has no shelf of its own. Count its parts.")}]}

  defp counted(_not_said, _place, _shelf, _rows, _opts), do: :ok

  defp low(%{low_from: low_from}, shelf, rows, opts) when is_integer(low_from),
    do: shelf |> MishkaCommerce.set_low_from(low_from, opts) |> done(rows)

  defp low(_not_said, _shelf, _rows, _opts), do: :ok

  defp done({:ok, _shelf}, _rows), do: :ok
  defp done({:error, error}, rows), do: Wrong.of(error, rows)
end
