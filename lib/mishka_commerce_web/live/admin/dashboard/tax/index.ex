# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Tax.Index do
  @moduledoc """
  The tax of one store, `/admin/dashboard/commerce/tax`.

    * **Where the store collects tax** (`MishkaCommerce.Pay.Fragments.TaxPlaces`): the places of the set of keys its tax
      service counts with. A new one is told to the service before it counts.
    * **What a cart is charged**: a cart of the usual size sent to one of them, asked of the service on a press and away
      from the page (`MishkaCommerce.Pay.TaxTry`).
    * **How it is worked out**: the service, and what is wrong when it does not work (`MishkaCommerce.Pay.Tax.service/1`).
    * **Prices and tax** and **Business buyers**, which are settings of the store.

  Commerce knows no rate, so none is on this page. The buyers marked "no tax" and the kinds of product are counted for who
  may read them.

  ## Places

    * `commerce:tax:buyers` - under "Business buyers", such as another check of a tax number

  Another tax service is a plugin of `commerce:tax:services`.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.tax")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.{Events, Money, Permissions, Settings, Topics}
  alias MishkaCommerce.Pay.{Report, Tax, TaxRegistration, TaxTry}
  alias MishkaCommerce.Store.Helpers.Rates
  alias MishkaCommerceWeb.{Components, Design, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Pay.{Asked, TaxPlace}
  alias MishkaCommerceWeb.Shared.{FormWindow, Refusal, StoreName, StorePick}
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast
  alias MishkaPay.Provider

  @path "/admin/dashboard/commerce/tax"
  @table "commerce-tax-places"
  @windows %{collect: "commerce-tax-collect", number: "commerce-tax-number"}
  @in_prices "commerce.tax.in_prices"
  @prices ["commerce.tax.on_delivery", "commerce.tax.beside_price"]
  @buyers ["commerce.tax.ask_business", "commerce.tax.free_for_marked"]
  @kinds ["standard", "none"]
  @choices 4

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket),
      do:
        Topics.subscribe(["payments", "plugins", "store", "customers", "products"], user.site_id)

    new_socket =
      socket
      |> assign(
        page_title: gettext("Tax"),
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        table: @table,
        windows: @windows,
        tried: nil,
        answer: nil
      )
      |> read()
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()

    {:ok, new_socket}
  end

  defp read(%{assigns: %{site_id: nil}} = socket), do: assign(socket, :store?, false)

  defp read(%{assigns: %{site_id: site_id}} = socket) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{currency: _currency}} -> read(socket, site_id, scope(socket))
      _no_store -> assign(socket, :store?, false)
    end
  end

  defp read(socket, site_id, scope) do
    account = Tax.account(site_id)

    assign(socket,
      store?: true,
      account: account,
      service: Tax.service(site_id),
      places: places(account, scope),
      cart: scope |> MishkaCommerce.payment_report!() |> cart(),
      rules: Asked.rules(),
      settings: Map.new([@in_prices | @prices ++ @buyers], &{&1, Settings.get(&1, site_id)}),
      untaxed: untaxed(scope),
      kinds: kinds(scope)
    )
  end

  defp places({:ok, %{key_set: key_set}}, scope), do: MishkaCommerce.tax_places!(key_set, scope)
  defp places({:off, _why}, _scope), do: []

  # What a buyer usually pays here, or a plain sum while nobody did.
  defp cart(%{currency: currency} = report) do
    case Report.sums(report) do
      %{through: count, paid: %Money{minor: minor} = paid} when count > 0 and minor >= count ->
        %{paid | minor: div(minor, count)}

      _nothing_paid ->
        Rates.example(currency)
    end
  end

  defp untaxed(scope) do
    if may?(scope[:actor], :customer),
      do: count(&MishkaCommerce.untaxed_customers!/1, [], scope)
  end

  defp kinds(scope) do
    if may?(scope[:actor], :catalogue),
      do:
        for(
          kind <- @kinds,
          do: {kind, count(&MishkaCommerce.list_products!/1, [tax_kind: kind], scope)}
        )
  end

  defp count(list, filter, scope),
    do: list.([query: [filter: filter], page: [limit: 1, count: true]] ++ scope).count

  defp may?(actor, area),
    do: AccessPermissions.match?(actor, %{}, permissions: Permissions.names(area))

  @impl true
  def handle_event("setting", %{"key" => key}, socket) when key in @prices or key in @buyers,
    do: {:noreply, Asked.flip(socket, key, &refresh/1)}

  def handle_event("prices", %{"option" => option}, %{assigns: %{settings: settings}} = socket)
      when option in ["in", "out"] do
    if settings[@in_prices] == (option == "in"),
      do: {:noreply, socket},
      else: {:noreply, Asked.flip(socket, @in_prices, &refresh/1)}
  end

  def handle_event("try", %{"option" => id}, socket), do: {:noreply, try_cart(socket, id)}

  def handle_event("tax_stop_now", %{"id" => id}, socket) do
    new_socket =
      with {:ok, place} <- MishkaCommerce.tax_registration(id, scope(socket)),
           {:ok, place} <- MishkaCommerce.stop_collecting_tax(place, scope(socket)) do
        said = gettext("Tax is no longer collected in {$place}.", place: TaxPlace.name(place))
        socket |> refresh() |> Toast.push(:ok, said)
      else
        {:error, error} -> socket |> refresh() |> Toast.push(:error, Refusal.sentence(error))
      end

    {:noreply, new_socket}
  end

  def handle_event("commerce_part", %{"key" => key} = params, socket),
    do: {:noreply, Slots.handle(Events.tax_buyers(), key, socket, params)}

  @impl true
  def handle_async(:try, {:ok, {id, answer}}, %{assigns: %{tried: id}} = socket),
    do: {:noreply, assign(socket, :answer, answer)}

  def handle_async(:try, {:ok, _of_another_place}, socket), do: {:noreply, socket}

  def handle_async(:try, {:exit, _reason}, socket),
    do: {:noreply, assign(socket, :answer, {:error, Tax.not_now()})}

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @path)}

  def handle_info({:row_action, "tax_try", %{"id" => id}}, socket),
    do: {:noreply, try_cart(socket, id)}

  def handle_info({:row_action, "tax_stop", %{"id" => id}}, socket) do
    new_socket =
      case MishkaCommerce.tax_registration(id, scope(socket)) do
        {:ok, place} -> Ask.ask(socket, stopping(place), nil, "tax_stop_now", %{"id" => id})
        {:error, error} -> socket |> refresh() |> Toast.push(:error, Refusal.sentence(error))
      end

    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %TaxRegistration{} = place}, socket) do
    said =
      gettext("Carts sent to {$place} get its tax from now on.", place: TaxPlace.name(place))

    {:noreply, socket |> refresh() |> Toast.push(:ok, said)}
  end

  def handle_info({:form_saved, :update, %TaxRegistration{}}, socket),
    do: {:noreply, socket |> refresh() |> Toast.push(:ok, gettext("The tax number is saved."))}

  def handle_info({:commerce, _area, _moment, _about}, socket), do: {:noreply, refresh(socket)}
  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp stopping(place) do
    [
      title: gettext("Stop collecting tax in {$place}?", place: TaxPlace.name(place)),
      body:
        gettext(
          "A cart sent there gets no tax from now on. Orders that are placed do not change. The tax office there still has to be told by you."
        ),
      tone: :danger,
      confirm_label: gettext("Stop collecting")
    ]
  end

  # Only a place of the list is asked for, and the service answers away from the page.
  defp try_cart(%{assigns: %{places: places, site_id: site_id, cart: cart}} = socket, id) do
    case Enum.find(places, &(&1.id == id and TaxTry.possible?(&1))) do
      nil ->
        socket

      place ->
        socket
        |> assign(tried: id, answer: :asked)
        |> start_async(:try, fn -> {id, TaxTry.ask(site_id, cart, place)} end)
    end
  end

  defp scope(%{assigns: %{site_id: site_id, current_user: actor}}),
    do: [tenant: site_id, actor: actor]

  defp refresh(socket) do
    new_socket = socket |> assign(tried: nil, answer: nil) |> read()
    if key_set(new_socket.assigns), do: send_update(Table, id: @table, gervaz_refresh: true)
    new_socket
  end

  defp key_set(%{store?: true, account: {:ok, %{key_set: key_set}}}), do: key_set
  defp key_set(_no_account), do: nil

  defp said_of(%{store?: true, places: places, service: {:ok, service}} = assigns) do
    gettext("{$places}, {$prices}. Worked out by {$service} for each cart.",
      places: how_many(length(places)),
      prices: prices_said(assigns),
      service: service_name(service, assigns)
    )
  end

  defp said_of(%{store?: true}), do: gettext("No tax is added to any order right now.")

  defp said_of(_no_store),
    do: gettext("Where each store collects tax, and what a cart is charged.")

  defp how_many(count) do
    gettext(
      ".input {$count :number}\n.match $count\n0 {{Collected nowhere yet}}\none {{Collected in {$count} place}}\n* {{Collected in {$count} places}}",
      count: count
    )
  end

  defp prices_said(%{settings: %{@in_prices => true}}), do: gettext("inside the prices")
  defp prices_said(_added), do: gettext("added at the checkout")

  # The service of a provider is known by the provider's name.
  defp service_name(service, %{account: {:ok, %{provider: provider}}}) do
    if service == MishkaCommerce.Pay.TaxServices.OfProvider,
      do: Provider.label_of(provider),
      else: service.info().label
  end

  defp service_name(service, _no_account), do: service.info().label

  defp service_pill(%{service: {:ok, service}} = assigns),
    do: Design.pill(:ok, service_name(service, assigns))

  defp service_pill(%{service: {:broken, _why}}), do: Design.pill(:bad, gettext("Does not work"))
  defp service_pill(_off), do: Design.pill(:mute, gettext("None"))

  defp stats(%{places: places, settings: settings} = assigns) do
    [
      %{
        label: gettext("Places that collect"),
        value: Localized.number(length(places)),
        note: places_note(places),
        icon: "pin",
        tone: :ok,
        testid: "commerce-tax-stat-places"
      },
      %{
        label: gettext("Prices show"),
        value: if(settings[@in_prices], do: gettext("With tax"), else: gettext("Without tax")),
        note:
          if(settings[@in_prices],
            do: gettext("the total does not grow"),
            else: gettext("tax is a line at the checkout")
          ),
        icon: "tag",
        tone: :mute,
        testid: "commerce-tax-stat-prices"
      },
      %{
        label: gettext("Worked out by"),
        value: service_pill(assigns).label,
        note: mode_note(assigns),
        icon: "percent",
        testid: "commerce-tax-stat-service"
      }
    ]
  end

  defp places_note([]), do: gettext("none yet")

  defp places_note(places),
    do: places |> Enum.take(5) |> Enum.map(&TaxPlace.name/1) |> Localized.list()

  defp mode_note(%{account: {:ok, %{key_set: :test}}}), do: gettext("in test mode")
  defp mode_note(%{account: {:ok, _live}}), do: gettext("for each cart")
  defp mode_note(%{account: {:off, _why}}), do: gettext("no tax is added")

  defp choices(places) do
    for place <- places |> Enum.filter(&TaxTry.possible?/1) |> Enum.take(@choices),
        do: %{value: place.id, label: TaxPlace.name(place)}
  end

  defp steps do
    [
      {gettext("The address"),
       gettext("The checkout sends where the parcel goes, down to the postcode.")},
      {gettext("The kind of product"),
       gettext("Each line carries its kind, such as general goods or food.")},
      {gettext("The answer"),
       gettext("The service sends back the tax of each line. Commerce writes it on the order.")}
    ]
  end

  defp price_options do
    [
      %{value: "in", label: gettext("Tax is inside the prices")},
      %{value: "out", label: gettext("Tax is added at the checkout")}
    ]
  end

  defp price_note(%{settings: %{@in_prices => true}, cart: cart}) do
    gettext(
      "A price of {$amount} is what the buyer pays. Where a tax counts, it is taken out of the price, not added.",
      amount: Money.format(cart)
    )
  end

  defp price_note(%{cart: cart}) do
    gettext("A price of {$amount} is without tax. Where a tax counts, it is added on top.",
      amount: Money.format(cart)
    )
  end

  defp answer_lines(%{items: items, tax: tax, total: total, inside?: inside?}) do
    [
      %{
        key: "items",
        label: gettext("Items"),
        note: nil,
        value: Money.format(items),
        strong?: false
      },
      %{
        key: "tax",
        label: gettext("Tax"),
        note: if(inside? and tax.minor > 0, do: gettext("already inside the line above")),
        value: if(tax.minor == 0, do: gettext("None"), else: Money.format(tax)),
        strong?: false
      },
      %{
        key: "total",
        label: gettext("The buyer pays"),
        note: nil,
        value: Money.format(total),
        strong?: true
      }
    ]
  end

  defp answer_said(tried, places, answer) do
    place = Enum.find(places, &(&1.id == tried))

    [answer_why(place, answer), if(TaxTry.at_capital?(place), do: capital())]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  defp answer_why(place, %{tax: %{minor: 0}}),
    do:
      gettext("The service adds no tax to a cart sent to {$place}.", place: TaxPlace.name(place))

  defp answer_why(place, %{inside?: true}) do
    gettext("The tax of {$place} is already inside the prices, so the total does not grow.",
      place: TaxPlace.name(place)
    )
  end

  defp answer_why(place, _added),
    do: gettext("The tax of {$place} is added at the checkout.", place: TaxPlace.name(place))

  defp capital,
    do: gettext("The rate is that of its capital; another town can have its own.")

  defp untaxed_said(count, store) do
    gettext(
      ~s(.input {$count :number}\n.match $count\n0 {{No buyer of {$store} is marked "no tax" now.}}\none {{{$count} buyer of {$store} is marked "no tax" now.}}\n* {{{$count} buyers of {$store} are marked "no tax" now.}}),
      count: count,
      store: store
    )
  end

  defp kind_words("standard"),
    do: {gettext("Standard"), gettext("The usual rate of each place")}

  defp kind_words("none"), do: {gettext("Not taxed"), gettext("Set on the product itself")}

  defp products(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} product}}\n* {{{$count} products}}",
      count: count
    )
  end

  defp prices, do: @prices
  defp buyers, do: @buyers
  defp last(key), do: key |> String.split(".") |> List.last() |> String.replace("_", "-")
end
