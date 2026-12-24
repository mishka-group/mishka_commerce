# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Hooks.TopbarSearch do
  @moduledoc """
  What the search of the top bar finds in the shop (`MishkaCmsCore.Layouts.TopbarSearch`): orders, products and customers, each group
  for who may open its page, in the store of the person, or in every one for a master on All stores.

  It finds as the lists do, by the same calculations (`found_by`), so an order comes up by its number, its buyer, its city or
  what is in it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext
  use MishkaInstaller.Event.Hook, event: "topbar:search", initial: %{priority: 60}

  require Ash.Query

  alias MishkaCmsCore.{Localized, Settings}
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.{Amount, Permissions}
  alias MishkaCommerce.Buyers.{Customer, Helpers}
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Orders.{Order, OrderList}

  @root "/admin/dashboard/commerce"
  @rows 6

  @impl true
  def call(%{query: "", placeholder: nil, current_path: @root <> _page} = data),
    do: {:reply, %{data | placeholder: gettext("Search orders, products, customers…")}}

  def call(%{query: "" <> query, groups: groups, current_user: %{} = user} = data)
      when query != "",
      do: {:reply, %{data | groups: groups ++ found(query, user)}}

  def call(data), do: {:reply, data}

  defp found(query, user) do
    for {{area, label, read}, index} <- Enum.with_index(groups()),
        permission = Permissions.names(area),
        Settings.permitted?(%{permission: permission}, user) do
      %{
        id: "commerce-#{area}",
        label: label,
        rows: read.(query, user),
        priority: 30 + index,
        permission: permission
      }
    end
  end

  defp groups do
    [
      {:order, gettext("Orders"), &orders/2},
      {:catalogue, gettext("Products"), &products/2},
      {:customer, gettext("Customers"), &customers/2}
    ]
  end

  defp orders(text, %{site_id: site_id} = user) do
    Order
    |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
    |> OrderList.narrow(:q, text)
    |> Ash.Query.sort(placed_at: :desc)
    |> rows([:id, :number, :customer_name, :email, :total, :test])
    |> Enum.map(fn order ->
      %{
        title: order.number,
        detail: "#{order.customer_name || order.email} · #{Amount.words(order.total)}",
        icon: "hero-shopping-bag",
        link: "#{@root}/orders/#{order.id}"
      }
    end)
  end

  defp products(text, %{site_id: site_id} = user) do
    Product
    |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
    |> Ash.Query.filter(found_by(text: ^text))
    |> Ash.Query.sort(updated_at: :desc)
    |> Ash.Query.load(name_in: %{language: hd(Languages.site(site_id))})
    |> rows([:id, :price_from])
    |> Enum.map(fn product ->
      %{
        title: product.name_in || gettext("A product without a name"),
        detail: product.price_from && Amount.words(product.price_from),
        icon: "hero-cube",
        link: "#{@root}/products/#{product.id}"
      }
    end)
  end

  defp customers(text, %{site_id: site_id} = user) do
    Customer
    |> Ash.Query.for_read(Reader.action(site_id, :list, :master_list), %{}, Reader.opts(user))
    |> Ash.Query.filter(found_by(text: ^Helpers.sought(text)))
    |> Ash.Query.sort(inserted_at: :desc)
    |> rows([:id, :name, :email, :inserted_at])
    |> Enum.map(fn customer ->
      %{
        title: customer.name || to_string(customer.email),
        detail:
          if(customer.name,
            do: to_string(customer.email),
            else: Localized.date(customer.inserted_at)
          ),
        icon: "hero-user",
        link: "#{@root}/customers/#{customer.id}"
      }
    end)
  end

  defp rows(query, fields),
    do: query |> Ash.Query.select(fields) |> Ash.Query.limit(@rows) |> Ash.read!(page: false)
end
