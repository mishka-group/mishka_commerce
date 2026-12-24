# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Maps.Customers do
  @moduledoc """
  The customers, one a row, with the address their parcels go to. A customer is found by their id, else by their email.

  What only the staff may know, such as the tags and why somebody is blocked, is in the file of who may read it there. A yes to emails
  is written down as told to the staff, by the person who brings the file in, and a no takes the yes back. The orders, the money spent
  and the store credit are only for reading.
  """

  @behaviour MishkaCommerce.Io.Mapping

  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCommerce.Io.Cells, only: [joined: 1, money: 1, plain: 1]
  import MishkaCommerce.Io.Mapping, only: [column: 2, column: 3]

  require Ash.Query

  alias MishkaCommerce.Buyers.{Customer, Helpers}
  alias MishkaCommerce.Io.{Cells, OwnFields, Same, Wrong}

  @load [:main_address, :takes_emails, :credit]
  @address [
    {"address_name", :name},
    {"line1", :line1},
    {"line2", :line2},
    {"city", :city},
    {"region", :region},
    {"postcode", :postcode},
    {"country", :country}
  ]

  @impl true
  def key, do: "customers"

  @impl true
  def label, do: gettext("Customers")

  @impl true
  def permissions, do: ["admin:dashboard:commerce:customer", "admin:api:commerce:customer"]

  @impl true
  def find_by, do: [{gettext("Email"), "email"}]

  @impl true
  def columns(site_id) do
    [
      column("id", gettext("Id")),
      column("name", gettext("Name")),
      column("local_name", gettext("Name in other letters")),
      column("email", gettext("Email")),
      column("phone", gettext("Phone")),
      column("language", gettext("Language")),
      column("tags", gettext("Tags")),
      column("agreed", gettext("Said yes to emails"), :yes_no),
      column("address_name", gettext("Name at the address")),
      column("line1", gettext("Street and number")),
      column("line2", gettext("Second line")),
      column("city", gettext("City")),
      column("region", gettext("State or province")),
      column("postcode", gettext("Postcode")),
      column("country", gettext("Country")),
      column("tax_number", gettext("Tax number")),
      column("no_tax_reason", gettext("Why they pay no tax")),
      column("blocked", gettext("Blocked"), :read_only),
      column("credit", gettext("Store credit"), :read_only),
      column("joined", gettext("Customer since"), :read_only)
    ] ++ OwnFields.columns(:customer, site_id)
  end

  @impl true
  def query(%{opts: opts}),
    do:
      Customer
      |> Ash.Query.for_read(:list, %{}, opts)
      |> Ash.Query.filter(is_nil(erased_at))
      |> Ash.Query.load(@load)

  @impl true
  def rows(customers, scope) do
    own = OwnFields.cells(customers, :customer, scope)
    Enum.zip_with(customers, own, &[Map.merge(of_customer(&1), &2)])
  end

  defp of_customer(customer) do
    Map.merge(address(customer.main_address), %{
      "id" => customer.id,
      "name" => plain(customer.name),
      "local_name" => plain(customer.local_name),
      "email" => plain(customer.email),
      "phone" => plain(customer.phone),
      "language" => plain(customer.language),
      "tags" => tags(customer.tags),
      "agreed" => plain(customer.takes_emails),
      "tax_number" => plain(customer.tax_number),
      "no_tax_reason" => if(customer.no_tax == true, do: plain(customer.no_tax_reason)),
      "blocked" => plain(customer.blocked),
      "credit" => money(customer.credit),
      "joined" => plain(customer.inserted_at)
    })
  end

  defp tags(tags) when is_list(tags), do: joined(tags)
  defp tags(_hidden), do: nil

  defp address(%{line1: _line} = address),
    do: Map.new(@address, fn {column, name} -> {column, plain(Map.fetch!(address, name))} end)

  defp address(_none), do: %{}

  @impl true
  def find([%{cells: cells}], %{run: %{find_by: by}} = scope),
    do: {:ok, Enum.find_value(Enum.uniq([by, "id", "email"]), &by(&1, cells, scope))}

  defp by("id", %{"id" => id}, scope),
    do: if(id = Cells.id(id), do: one(Ash.Query.filter(Customer, id == ^id), scope))

  defp by("email", %{"email" => email}, scope) do
    case Helpers.email(email) do
      "" -> nil
      email -> one(Ash.Query.filter(Customer, email_is == ^email), scope)
    end
  end

  defp by(_column, _cells, _scope), do: nil

  defp one(query, %{opts: opts}),
    do:
      query
      |> Ash.Query.for_read(:list, %{}, opts)
      |> Ash.Query.filter(is_nil(erased_at))
      |> Ash.Query.load(@load)
      |> Ash.Query.limit(1)
      |> Ash.read_one!()

  @impl true
  def addresses([%{cells: cells}], scope), do: OwnFields.addresses(cells, :customer, scope)

  @impl true
  def write(
        [%{line: line, cells: cells}] = rows,
        customer,
        %{opts: opts, site_id: site_id} = scope
      ) do
    shown = if customer, do: [customer] |> rows(scope) |> hd() |> hd(), else: %{}
    said = cells |> Same.changed(shown, columns(site_id)) |> Map.delete("id")

    if customer && said == %{} do
      {:ok, :same}
    else
      with {:ok, attrs} <- Cells.read(said, line, kinds()),
           {:ok, custom} <- OwnFields.read(said, line, :customer, scope),
           {:ok, customer} <- contact(customer, attrs, rows, opts),
           {:ok, customer} <- tagged(customer, attrs, rows, opts),
           {:ok, customer} <- taxed(customer, attrs, rows, opts),
           {:ok, customer} <- own(customer, custom, rows, opts),
           {:ok, _customer} <- agreed(customer, attrs, rows, opts),
           {:ok, _address} <- at(customer, attrs, cells, rows, opts) do
        {:ok, :done}
      end
    end
  end

  defp kinds do
    texts = ~w(name local_name email phone language tax_number no_tax_reason)a
    address = for {column, name} <- @address, do: {column, :"at_#{name}", :text}

    Enum.map(texts, &{to_string(&1), &1, :text}) ++
      [{"tags", :tags, :list}, {"agreed", :agreed, :yes_no}] ++ address
  end

  @contact [:name, :local_name, :email, :phone, :language]

  defp contact(nil, attrs, rows, opts),
    do: attrs |> Map.take(@contact) |> MishkaCommerce.create_customer(opts) |> done(rows)

  defp contact(customer, attrs, rows, opts) do
    case Map.take(attrs, @contact) do
      none when none == %{} -> {:ok, customer}
      some -> customer |> MishkaCommerce.update_customer(some, opts) |> done(rows)
    end
  end

  defp tagged(%{tags: held} = customer, %{tags: tags}, rows, opts) when is_list(held) do
    steps =
      Enum.map(tags -- held, &fn customer -> MishkaCommerce.tag_customer(customer, &1, opts) end) ++
        Enum.map(
          held -- tags,
          &fn customer -> MishkaCommerce.untag_customer(customer, &1, opts) end
        )

    each(steps, customer, rows)
  end

  defp tagged(customer, _not_said, _rows, _opts), do: {:ok, customer}

  defp taxed(customer, attrs, rows, opts) do
    steps =
      for {name, value} <- Map.take(attrs, [:tax_number, :no_tax_reason]) do
        fn customer -> tax(name, value, customer, opts) end
      end

    each(steps, customer, rows)
  end

  defp tax(:tax_number, number, customer, opts),
    do: MishkaCommerce.set_customer_tax_number(customer, number, opts)

  defp tax(:no_tax_reason, nil, %{no_tax: true} = customer, opts),
    do: MishkaCommerce.charge_customer_tax(customer, %{}, opts)

  defp tax(:no_tax_reason, nil, customer, _opts), do: {:ok, customer}

  defp tax(:no_tax_reason, reason, customer, opts),
    do: MishkaCommerce.stop_customer_tax(customer, reason, opts)

  defp own(customer, custom, _rows, _opts) when custom == %{}, do: {:ok, customer}

  defp own(customer, custom, rows, opts),
    do: customer |> MishkaCommerce.save_customer_fields(custom, opts) |> done(rows)

  defp agreed(customer, %{agreed: true}, rows, opts),
    do: customer.id |> MishkaCommerce.give_consent(:email, opts) |> done(rows)

  defp agreed(%{id: id} = customer, %{agreed: no}, rows, opts) when no in [false, nil] do
    case MishkaCommerce.customer_consent(id, :email, opts) do
      {:ok, %{agreed: true} = consent} ->
        consent |> MishkaCommerce.withdraw_consent(%{}, opts) |> done(rows)

      _never_said_yes ->
        {:ok, customer}
    end
  end

  defp agreed(customer, _not_said, _rows, _opts), do: {:ok, customer}

  defp at(%{id: id} = customer, attrs, cells, rows, opts) do
    given =
      for {_column, name} <- @address,
          {:ok, value} <- [Map.fetch(attrs, :"at_#{name}")],
          into: %{},
          do: {name, value}

    cond do
      given == %{} ->
        {:ok, nil}

      match?(%{line1: _line}, customer.main_address) ->
        customer.main_address |> MishkaCommerce.update_address(given, opts) |> done(rows)

      Enum.all?(given, fn {_name, value} -> is_nil(value) end) ->
        {:ok, nil}

      true ->
        given = Map.merge(%{name: String.trim(cells["name"] || ""), default_ship: true}, given)
        id |> MishkaCommerce.add_address(given, opts) |> done(rows)
    end
  end

  defp each(steps, customer, rows) do
    Enum.reduce_while(steps, {:ok, customer}, fn step, {:ok, customer} ->
      case customer |> step.() |> done(rows) do
        {:ok, customer} -> {:cont, {:ok, customer}}
        wrong -> {:halt, wrong}
      end
    end)
  end

  defp done({:ok, record}, _rows), do: {:ok, record}
  defp done({:error, error}, rows), do: Wrong.of(error, rows)
end
