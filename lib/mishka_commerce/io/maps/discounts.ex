# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Maps.Discounts do
  @moduledoc """
  The discounts, one a row, each with the code a buyer types. One is found by its id, else by its code. The products it is for are named
  by a SKU of each, the collections by their address.

  The many single codes of a discount are not here: they have a file of their own on its page. A discount of a plugin's kind is written
  without what that kind keeps, which may be a secret, so it is made on its own page. One that ran already starts the day it is brought in.
  """

  @behaviour MishkaCommerce.Io.Mapping

  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCommerce.Io.Cells, only: [joined: 1, money: 1, plain: 1, yes_no: 1]
  import MishkaCommerce.Io.Mapping, only: [column: 2, column: 3]

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Collection, Variant}
  alias MishkaCommerce.Catalogue.Helpers.Stores
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Io.{Cells, Mapping, Same, Wrong}
  alias MishkaCommerce.Offers.{Codes, Discount}

  @load [:code]

  @impl true
  def key, do: "discounts"

  @impl true
  def label, do: gettext("Discounts")

  @impl true
  def permissions, do: ["admin:dashboard:commerce:discount", "admin:api:commerce:discount"]

  @impl true
  def find_by, do: [{gettext("Code"), "code"}]

  @impl true
  def columns(_site_id) do
    [
      column("id", gettext("Id")),
      column("name", gettext("Name")),
      column("code", gettext("Code")),
      column("status", gettext("Status")),
      column("kind", gettext("Kind")),
      column("percent", gettext("Percent"), :number),
      column("amount", gettext("Amount"), :number),
      column("buy_count", gettext("Buy"), :number),
      column("get_count", gettext("Get"), :number),
      column("cart_from", gettext("From a cart of"), :number),
      column("currency", gettext("Currency")),
      column("automatic", gettext("By itself"), :yes_no),
      column("starts_on", gettext("First day")),
      column("ends_on", gettext("Last day")),
      column("limit_total", gettext("Uses in all"), :number),
      column("once_per_customer", gettext("Once a customer"), :yes_no),
      column("first_order_only", gettext("First order only"), :yes_no),
      column("together", gettext("Together with others")),
      column("products", gettext("Products")),
      column("collections", gettext("Collections")),
      column("uses", gettext("Used"), :read_only)
    ]
  end

  @impl true
  def query(%{opts: opts}),
    do: Discount |> Ash.Query.for_read(:list, %{}, opts) |> Ash.Query.load(@load)

  @impl true
  def rows(discounts, %{site_id: site_id}) do
    system = [tenant: site_id, authorize?: false]
    skus = skus(Enum.flat_map(discounts, & &1.product_ids), system)
    slugs = slugs(Enum.flat_map(discounts, & &1.collection_ids), system)

    for discount <- discounts do
      [
        %{
          "id" => discount.id,
          "name" => discount.name,
          "code" => plain(discount.code),
          "status" => plain(discount.status),
          "kind" => discount.kind,
          "percent" => discount.percent,
          "amount" => money(discount.amount),
          "buy_count" => discount.buy_count,
          "get_count" => discount.get_count,
          "cart_from" => money(discount.cart_from),
          "currency" => discount.currency,
          "automatic" => yes_no(discount.automatic),
          "starts_on" => plain(discount.starts_on),
          "ends_on" => plain(discount.ends_on),
          "limit_total" => discount.limit_total,
          "once_per_customer" => yes_no(discount.once_per_customer),
          "first_order_only" => yes_no(discount.first_order_only),
          "together" => plain(discount.together),
          "products" => joined(for id <- discount.product_ids, sku = skus[id], do: sku),
          "collections" => joined(for id <- discount.collection_ids, slug = slugs[id], do: slug),
          "uses" => discount.uses_count
        }
      ]
    end
  end

  defp skus([], _opts), do: %{}

  defp skus(ids, opts) do
    Variant
    |> Ash.Query.filter(product_id in ^Enum.uniq(ids))
    |> Ash.Query.select([:id, :product_id, :sku, :position])
    |> Ash.Query.sort(position: :desc)
    |> Ash.read!(opts)
    |> Map.new(&{&1.product_id, &1.sku})
  end

  defp slugs([], _opts), do: %{}

  defp slugs(ids, opts) do
    Collection
    |> Ash.Query.filter(id in ^Enum.uniq(ids))
    |> Ash.Query.select([:id, :slug])
    |> Ash.read!(opts)
    |> Map.new(&{&1.id, &1.slug})
  end

  @impl true
  def find([%{cells: cells}], %{run: %{find_by: by}} = scope),
    do: {:ok, Enum.find_value(Enum.uniq([by, "id", "code"]), &by(&1, cells, scope))}

  defp by("id", %{"id" => id}, scope),
    do: if(id = Cells.id(id), do: one(Ash.Query.filter(Discount, id == ^id), scope))

  defp by("code", %{"code" => code}, scope) do
    case Codes.read(code) do
      nil ->
        nil

      code ->
        Discount
        |> Ash.Query.filter(
          exists(
            codes,
            is_nil(batch) and is_nil(retired_at) and code_is(text: ^code)
          )
        )
        |> one(scope)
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
  def write(
        [%{line: line, cells: cells}] = rows,
        discount,
        %{opts: opts, site_id: site_id} = scope
      ) do
    shown = if discount, do: [discount] |> rows(scope) |> hd() |> hd(), else: %{}
    said = cells |> Same.changed(shown, columns(site_id)) |> Map.delete("id")

    if discount && said == %{} do
      {:ok, :same}
    else
      with {:ok, attrs} <- Cells.read(said, line, kinds(cells, scope)),
           {:ok, attrs} <- for_what(attrs, line, scope),
           {:ok, _discount} <- save(discount, Map.delete(attrs, :currency), rows, opts),
           do: {:ok, :done}
    end
  end

  defp kinds(_cells, %{site_id: site_id} = scope) do
    currency =
      Mapping.once(scope, :currency, fn -> Stores.currencies([site_id])[site_id] end)

    [
      {"name", :name, :text},
      {"code", :code, :text},
      {"status", :status, {:one_of, [:draft, :on, :paused]}},
      {"kind", :kind, :text},
      {"percent", :percent, :whole},
      {"currency", :currency, {:currency, currency}},
      {"amount", :amount, {:money, currency}},
      {"cart_from", :cart_from, {:money, currency}},
      {"buy_count", :buy_count, :whole},
      {"get_count", :get_count, :whole},
      {"automatic", :automatic, :yes_no},
      {"starts_on", :starts_on, :date},
      {"ends_on", :ends_on, :date},
      {"limit_total", :limit_total, :whole},
      {"once_per_customer", :once_per_customer, :yes_no},
      {"first_order_only", :first_order_only, :yes_no},
      {"together", :together, {:one_of, [:none, :delivery, :any]}},
      {"products", :products, :list},
      {"collections", :collections, :list}
    ]
  end

  defp for_what(attrs, line, %{opts: opts}) do
    {products, attrs} = Map.pop(attrs, :products)
    {collections, attrs} = Map.pop(attrs, :collections)

    with {:ok, products} <- ids(products, line, "products", &product(&1, opts)),
         {:ok, collections} <- ids(collections, line, "collections", &collection(&1, opts)) do
      attrs = if products, do: Map.put(attrs, :product_ids, products), else: attrs
      {:ok, if(collections, do: Map.put(attrs, :collection_ids, collections), else: attrs)}
    end
  end

  defp ids(nil, _line, _column, _find), do: {:ok, nil}

  defp ids(names, line, column, find) do
    found = Enum.map(names, &{&1, find.(&1)})

    case Enum.find(found, fn {_name, id} -> is_nil(id) end) do
      nil ->
        ids = found |> Enum.map(&elem(&1, 1)) |> Enum.uniq()
        {:ok, ids}

      {name, nil} ->
        {:error,
         [{line, column, gettext("The store has no “{$name}”. Bring it in first.", name: name)}]}
    end
  end

  defp product(sku, opts) do
    Variant
    |> Ash.Query.for_read(:read, %{}, as_system(opts))
    |> Ash.Query.filter(sku == ^sku)
    |> Ash.Query.select([:id, :product_id])
    |> Ash.Query.limit(1)
    |> Ash.read_one!()
    |> then(&(&1 && &1.product_id))
  end

  defp collection(address, opts) do
    Collection
    |> Ash.Query.for_read(:list, %{}, as_system(opts))
    |> Ash.Query.filter(slug == ^address)
    |> Ash.Query.select([:id])
    |> Ash.Query.limit(1)
    |> Ash.read_one!()
    |> then(&(&1 && &1.id))
  end

  defp as_system(opts), do: [tenant: opts[:tenant], authorize?: false]

  defp save(nil, attrs, rows, opts) do
    {status, attrs} = Map.pop(attrs, :status)

    start = start(status, attrs[:starts_on], opts[:tenant])
    attrs = attrs |> Map.reject(fn {_name, value} -> is_nil(value) end) |> Map.put(:start, start)
    attrs = if start == :now, do: Map.delete(attrs, :starts_on), else: attrs

    with {:ok, discount} <- attrs |> MishkaCommerce.create_discount(opts) |> done(rows),
         do: turned(discount, status, rows, opts)
  end

  defp save(discount, attrs, rows, opts) do
    {status, attrs} = Map.pop(attrs, :status)
    {code, attrs} = Map.pop(attrs, :code)
    attrs = if code, do: Map.put(attrs, :new_code, code), else: attrs

    with {:ok, discount} <- changed(discount, attrs, rows, opts),
         do: turned(discount, status, rows, opts)
  end

  defp changed(discount, attrs, _rows, _opts) when attrs == %{}, do: {:ok, discount}

  defp changed(%{kind: kind}, %{kind: another}, [%{line: line}], _opts) when another != kind,
    do:
      {:error, [{line, "kind", gettext("The kind of a discount stays. Make another discount.")}]}

  defp changed(discount, attrs, rows, opts),
    do: discount |> MishkaCommerce.update_discount(Map.delete(attrs, :kind), opts) |> done(rows)

  defp start(status, _day, _site_id) when status in [nil, :draft], do: :draft
  defp start(_running, nil, _site_id), do: :now

  defp start(_running, day, site_id),
    do: if(Date.after?(day, TimeZones.today(site_id)), do: :later, else: :now)

  defp turned(%{status: same} = discount, same, _rows, _opts), do: {:ok, discount}
  defp turned(discount, nil, _rows, _opts), do: {:ok, discount}

  defp turned(%{status: :on} = discount, :paused, rows, opts),
    do: discount |> MishkaCommerce.pause_discount(%{}, opts) |> done(rows)

  defp turned(%{status: :paused} = discount, :on, rows, opts),
    do: discount |> MishkaCommerce.resume_discount(%{}, opts) |> done(rows)

  defp turned(%{status: :draft} = discount, :on, rows, opts),
    do: discount |> MishkaCommerce.start_discount(%{}, opts) |> done(rows)

  defp turned(_discount, _another, [%{line: line}], _opts),
    do:
      {:error,
       [{line, "status", gettext("A discount that ran does not become a draft again. Pause it.")}]}

  defp done({:ok, record}, _rows), do: {:ok, record}
  defp done({:error, error}, rows), do: Wrong.of(error, rows)
end
