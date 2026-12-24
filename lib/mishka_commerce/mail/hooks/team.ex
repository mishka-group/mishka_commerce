# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Hooks.Team do
  @moduledoc """
  Tells the people of a store in the notification centre of the CMS (`MishkaCmsCore.Notify`) what they asked to be told. It is no email of
  the store: each person picks the bell, an email or both there. The store switches each notice on the page Emails
  (`commerce.notices.*`), and a test order tells nobody.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Notify
  alias MishkaCommerce.{Failure, Permissions, Settings}
  alias MishkaCommerce.Mail.Goods
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Store.Helpers.ShopLanguages

  @doc "The switches, in the order of the page."
  @spec keys() :: [String.t()]
  def keys, do: ["commerce.notices.order", "commerce.notices.stock"]

  @doc "Tells of a new order, by its id."
  @spec order(String.t(), String.t()) :: :ok
  def order(id, site_id) do
    with true <- Settings.get("commerce.notices.order", site_id),
         {:ok, %{test: false} = order} <- Ash.get(Order, id, tenant: site_id, authorize?: false) do
      told(site_id, Permissions.names(:order), %{
        type: "commerce:order:placed",
        title: gettext_noop("A new order"),
        body: order.number,
        link: "/admin/dashboard/commerce/orders/#{id}"
      })
    else
      _off -> :ok
    end
  end

  @doc "Tells that a product runs low, by its id."
  @spec stock(String.t(), String.t()) :: :ok
  def stock(id, site_id) do
    with true <- Settings.get("commerce.notices.stock", site_id),
         [language | _others] = ShopLanguages.shown(site_id),
         %{name: name} <- Goods.product(id, language, site_id) do
      told(site_id, Permissions.names(:stock), %{
        type: "commerce:stock:ran_low",
        title: gettext_noop("A product runs low"),
        body: name,
        severity: :warning,
        link: "/admin/dashboard/commerce/stock"
      })
    else
      _off -> :ok
    end
  end

  defp told(site_id, permissions, news) do
    news = Map.merge(%{severity: :info, source: "mishka_commerce"}, news)

    case Notify.deliver(news, tenant_permissions: permissions, site_id: site_id) do
      {:error, error} -> Failure.log("telling the team of a store", :error, error, [])
      _told -> :ok
    end
  end

  defmodule Placed do
    @moduledoc "A new order, on `commerce:order:placed`."
    use MishkaInstaller.Event.Hook, event: "commerce:order:placed", initial: %{priority: 70}

    alias MishkaCommerce.Mail.Hooks.Team

    @impl true
    def call(%{site_id: site_id, order: %{id: id}} = data) do
      Team.order(id, site_id)
      {:reply, data}
    end

    def call(data), do: {:reply, data}
  end

  defmodule Low do
    @moduledoc "A product that runs low, on `commerce:stock:ran_low`."
    use MishkaInstaller.Event.Hook, event: "commerce:stock:ran_low", initial: %{priority: 70}

    alias MishkaCommerce.Mail.Hooks.Team

    @impl true
    def call(%{site_id: site_id, product_id: id, state: :low} = data) do
      Team.stock(id, site_id)
      {:reply, data}
    end

    def call(data), do: {:reply, data}
  end
end
