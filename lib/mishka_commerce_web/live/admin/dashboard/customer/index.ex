# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Customer.Index do
  @moduledoc """
  One customer, `/admin/dashboard/commerce/customers/:id`: who they are, their store credit, their addresses,
  tags, notes and tax, what they said yes to, and what happened.

  Everything on it is read and written in the customer's own store, for a master on All stores too
  (`MishkaCmsCore.Accounts.AdminSite.acting/2`). A customer of another store, and one that never was, is the
  same "not here", as is an id that is none. One who was merged into another opens the one who stayed. The address holds the id alone.

  ## Places

    * `commerce:customer:actions` - a button of the header
    * `commerce:customer:tiles` - a number above the page
    * `commerce:customer:main` - a card of the wide column, such as their orders
    * `commerce:customer:credit` - another way to earn or spend a balance, in the card of the credit
    * `commerce:customer:timeline` - its own events, under what happened
    * `commerce:customer:side` - a card of the narrow column

  Each part is given the customer as its record.

  The page reads its own again when another person or a job changes something of a customer. A read that fails for another
  reason than "not here" is logged, and the page says no more than that.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.customer")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias Ash.Error.Query.NotFound
  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, RecordPage, Windows}
  alias MishkaCommerce.{Amount, Buyers, Events, Failure}

  alias MishkaCommerce.Buyers.{
    Address,
    Customer,
    CustomerEvent,
    CustomerNote,
    Helpers,
    MergeForm,
    StoreCredit,
    TagForm,
    TaxForm,
    TaxNumber
  }

  alias MishkaCommerce.Custom.FieldsForm
  alias MishkaCommerce.Helpers.Currencies
  alias MishkaCommerceWeb.{Components, Design, Slots, UIAdapter}
  alias MishkaCommerceWeb.FieldTypes.Countries
  alias MishkaCommerceWeb.Parts.Buyers.{Lines, List, MergeWindow}
  alias MishkaCommerceWeb.Parts.Custom.FieldsCard
  alias MishkaCommerceWeb.Parts.Orders.OrdersOf
  alias MishkaCommerceWeb.Shared.{DoneBy, FormWindow, LiveSwitch, StoreName}
  alias MishkaGervaz.Table.Web.Live
  alias MishkaGervaz.Toast

  @load [
    :city,
    :country,
    :has_account,
    :is_erased,
    :takes_emails,
    :credit_currency,
    :notes_count,
    :main_address
  ]
  @tables %{
    StoreCredit => "commerce-customer-credit",
    CustomerNote => "commerce-customer-notes",
    Address => "commerce-customer-addresses",
    CustomerEvent => "commerce-customer-history"
  }
  @orders "commerce-customer-orders"
  @windows %{
    edit: "commerce-customer-edit",
    credit: "commerce-customer-credit-form",
    note: "commerce-customer-note-form",
    tag: "commerce-customer-tag-form",
    tax: "commerce-customer-tax-form",
    address: "commerce-customer-address-form"
  }
  @reasons %{
    "block" => :block_customer,
    "stop_tax" => :stop_customer_tax
  }

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Customer"),
        id: id,
        customer: nil,
        orders: @orders,
        tables: @tables,
        windows: @windows
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> MergeWindow.attach()
      |> LiveSwitch.tables(["customers", "orders"], &heard/1)
      |> found(id)

    {:ok, new_socket}
  end

  defp found(%{assigns: %{current_user: user}} = socket, id) do
    case customer(user, id) do
      {:ok, %{merged_into_id: nil} = customer} -> about(socket, customer)
      {:ok, %{merged_into_id: kept}} -> push_navigate(socket, to: List.path(kept), replace: true)
      not_here -> socket |> assign(:customer, nil) |> tap(fn _socket -> unread(not_here) end)
    end
  end

  defp unread({:error, %{errors: [%NotFound{} | _none]}}), do: :ok
  defp unread(:error), do: :ok

  defp unread({:error, error}),
    do: Failure.log("a customer was not read for their page", :error, error, [])

  defp customer(user, id) do
    with {:ok, id} <- Ecto.UUID.cast(id), do: read(user, id)
  end

  defp read(%{site_id: nil} = master, id),
    do: MishkaCommerce.master_get_customer(id, actor: master, load: @load)

  defp read(%{site_id: site_id} = user, id),
    do: MishkaCommerce.get_customer(id, actor: user, tenant: site_id, load: @load)

  defp about(socket, %{site_id: site_id} = customer) do
    acting = AdminSite.acting(socket.assigns.current_user, site_id)
    user = if socket.assigns.current_user.site_id, do: socket.assigns.current_user, else: acting
    opts = [actor: user, tenant: site_id]
    profile = MishkaCommerce.public_store_profile!(opts)

    socket
    |> assign(
      customer: customer,
      user: user,
      store: socket.assigns.all_sites && StoreName.of(site_id),
      balance: Buyers.credit(customer),
      currency: profile.currency,
      sold: OrdersOf.of_customer(customer, user, profile.currency),
      zone: profile.time_zone,
      consent: consent(customer, opts),
      merged: MishkaCommerce.customers_merged_with!(customer.id, opts)
    )
    |> MergeWindow.about(customer, user)
  end

  defp consent(%{id: id}, opts),
    do: MishkaCommerce.customer_consent!(id, :email, opts ++ [not_found_error?: false])

  defp heard(%{assigns: %{customer: nil}} = socket), do: socket

  defp heard(socket), do: again(socket)

  defp refresh_lists,
    do:
      Enum.each([@orders | Map.values(@tables)], &send_update(Live, id: &1, gervaz_refresh: true))

  ## The buttons

  @impl true
  def handle_event("emails", _params, %{assigns: %{consent: %{agreed: true} = consent}} = socket) do
    done = MishkaCommerce.withdraw_consent(consent, as(socket))
    words = gettext("{$name} gets no more news by email.", name: name(socket))
    {:noreply, said(socket, done, words, undo: :agree)}
  end

  def handle_event("emails", _params, socket) do
    confirm = [
      title: gettext("Did {$name} say yes to emails?", name: name(socket)),
      body:
        gettext(
          "Only turn it on when they told you so. The date and your name are kept as proof."
        ),
      confirm_label: gettext("They said yes")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, "agreed")}
  end

  def handle_event("agreed", _params, socket) do
    done = MishkaCommerce.give_consent(socket.assigns.customer.id, :email, %{}, as(socket))
    words = gettext("{$name} takes emails now.", name: name(socket))
    {:noreply, said(socket, done, words, undo: :withdraw)}
  end

  def handle_event("untag", %{"tag" => tag}, socket) when is_binary(tag) do
    done = MishkaCommerce.untag_customer(socket.assigns.customer, tag, as(socket))
    {:noreply, said(socket, done, gettext("The tag is off."), undo: {:tag, tag})}
  end

  def handle_event("ask_block", _params, socket) do
    confirm = [
      title: gettext("Block {$name}?", name: name(socket)),
      body:
        gettext(
          "The checkout will not take an order from this email or address. They are not told why. You can lift it at any time."
        ),
      tone: :danger,
      confirm_label: gettext("Block"),
      reason: [
        label: gettext("Why, for your team"),
        placeholder: gettext("Such as: three parcels refused at the door"),
        required: true
      ]
    ]

    {:noreply, Ask.ask(socket, confirm, nil, "block")}
  end

  def handle_event("lift_block", _params, socket) do
    done = MishkaCommerce.unblock_customer(socket.assigns.customer, as(socket))
    {:noreply, said(socket, done, gettext("{$name} can order again.", name: name(socket)))}
  end

  def handle_event("tax", _params, %{assigns: %{customer: %{no_tax: true}}} = socket) do
    done = MishkaCommerce.charge_customer_tax(socket.assigns.customer, as(socket))
    words = gettext("{$name} pays tax again, from the next order.", name: name(socket))
    {:noreply, said(socket, done, words)}
  end

  def handle_event("tax", _params, socket) do
    confirm = [
      title: gettext("Charge no tax to {$name}?", name: name(socket)),
      body: gettext("It counts from their next order, not for the ones before."),
      tone: :warn,
      confirm_label: gettext("Charge no tax"),
      reason: [
        label: gettext("Why, for your books"),
        placeholder: gettext("Such as: a school, with a certificate"),
        required: true
      ]
    ]

    {:noreply, Ask.ask(socket, confirm, nil, "stop_tax")}
  end

  def handle_event(event, %{"reason" => reason}, socket)
      when is_map_key(@reasons, event) and is_binary(reason) do
    done = apply(MishkaCommerce, @reasons[event], [socket.assigns.customer, reason, as(socket)])
    {:noreply, said(socket, done, reasoned(event, name(socket)))}
  end

  def handle_event("commerce_part", %{"key" => key} = params, socket),
    do: {:noreply, Slots.handle(Events.customer_actions(), key, socket, params)}

  defp reasoned("block", name), do: gettext("{$name} is blocked.", name: name)

  defp reasoned("stop_tax", name),
    do: gettext("{$name} pays no tax, from the next order.", name: name)

  ## What the forms tell the page

  @impl true
  def handle_info(
        {:commerce, "customers", _moment, %{id: id}} = message,
        %{assigns: %{customer: %{id: id}}} = socket
      ),
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)}

  def handle_info({:form_saved, _mode, record}, socket),
    do: {:noreply, saved(record, again(socket))}

  def handle_info({:row_action, "address_main", %{"id" => id}}, socket) do
    done = MishkaCommerce.send_parcels_here(id, as(socket))
    {:noreply, said(socket, done, gettext("Their parcels go there from now on."))}
  end

  def handle_info({:toast_undo, undo}, socket) do
    {:noreply, said(socket, undone(undo, socket), gettext("It is as it was before."))}
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp undone(:agree, %{assigns: %{customer: %{id: id}}} = socket),
    do: MishkaCommerce.give_consent(id, :email, %{}, as(socket))

  defp undone(:withdraw, %{assigns: %{consent: %{agreed: true} = consent}} = socket),
    do: MishkaCommerce.withdraw_consent(consent, as(socket))

  defp undone(:withdraw, _socket), do: {:ok, :withdrawn_meanwhile}

  defp undone({:tag, tag}, socket),
    do: MishkaCommerce.tag_customer(socket.assigns.customer, tag, as(socket))

  defp undone({:untag, tag}, socket),
    do: MishkaCommerce.untag_customer(socket.assigns.customer, tag, as(socket))

  defp saved(%Customer{}, socket), do: ok(socket, gettext("Their details are saved."))
  defp saved(%Address{}, socket), do: ok(socket, gettext("The address is saved."))
  defp saved(%CustomerNote{}, socket), do: ok(socket, gettext("The note is saved."))

  defp saved(%FieldsForm{}, socket), do: ok(socket, gettext("The custom fields are saved."))

  defp saved(%TagForm{tag: tag}, socket) do
    words = gettext("\"{$tag}\" is on {$name}.", tag: tag, name: name(socket))
    Toast.push(socket, :ok, words, undo: {:untag, tag})
  end

  defp saved(%TaxForm{tax_number: nil}, socket),
    do: Toast.push(socket, :info, gettext("The tax number is removed."))

  defp saved(%TaxForm{}, socket),
    do: ok(socket, gettext("The tax number is saved. It is printed on their next invoices."))

  defp saved(%StoreCredit{amount: amount}, socket) do
    words =
      if Money.positive?(amount) do
        gettext("{$name} has {$balance} of store credit now.",
          name: name(socket),
          balance: Amount.words(socket.assigns.balance)
        )
      else
        gettext("It is taken away. {$balance} is left.",
          balance: Amount.words(socket.assigns.balance)
        )
      end

    ok(socket, words)
  end

  defp saved(%MergeForm{kept_id: id}, %{assigns: %{customer: %{id: id}}} = socket),
    do: ok(socket, gettext("The two are one customer now."))

  defp saved(%MergeForm{kept_id: id}, socket), do: push_navigate(socket, to: List.path(id))
  defp saved(_other, socket), do: socket

  defp ok(socket, words), do: Toast.push(socket, :ok, words)

  defp said(socket, done, words, opts \\ [])

  defp said(socket, {:ok, _row}, words, opts),
    do: socket |> again() |> Toast.push(:ok, words, opts)

  defp said(socket, {:error, error}, _words, _opts) do
    Failure.log("a customer was not changed", :error, error, [])

    words =
      gettext(
        "That was not saved: the customer was changed meanwhile. Look again and try once more."
      )

    socket |> again() |> Toast.push(:error, words)
  end

  defp again(%{assigns: %{customer: %{id: id}}} = socket) do
    new_socket = found(socket, id)
    if new_socket.assigns.customer, do: refresh_lists()
    new_socket
  end

  defp as(%{assigns: %{user: user, customer: %{site_id: site_id}}}),
    do: [actor: user, tenant: site_id]

  defp name(%{assigns: %{customer: customer}}), do: called(customer)

  ## The words of the page

  defp called(%{is_erased: true}), do: gettext("Erased customer")
  defp called(%{name: name}) when is_binary(name) and name != "", do: name
  defp called(%{email: email}), do: Helpers.readable(email)

  defp since(%{inserted_at: at}, zone), do: gettext("Here since {$day}", day: day(at, zone))

  defp day(at, zone), do: at |> DateTime.shift_zone!(zone) |> Localized.date()

  defp under(%{is_erased: true}), do: gettext("Erased. What is left is what the books need.")
  defp under(_customer), do: gettext("Who they are, what they have and what you know of them.")

  defp home(%{main_address: %{} = address}), do: Lines.one_line(address)
  defp home(_none), do: nil

  defp language(%{language: nil, site_id: site_id}),
    do: site_id |> Languages.primary() |> Localized.language()

  defp language(%{language: language}), do: Localized.language(language)

  defp emails(%{agreed: true, at: at}, zone),
    do: gettext("Yes, since {$day}", day: day(at, zone))

  defp emails(%{agreed: false, withdrawn_at: at}, zone),
    do: gettext("Taken back on {$day}", day: day(at, zone))

  defp emails(nil, _zone), do: gettext("Never said yes, so no news goes to them")

  defp proof(%{agreed: true, source: source}), do: Lines.source(source)
  defp proof(_none), do: nil

  defp fit(%{tax_number: nil}), do: nil
  defp fit(%{country: nil}), do: nil

  defp fit(%{tax_number: number, country: country}) do
    if TaxNumber.fits?(number, country),
      do: {:ok, gettext("Looks right for {$country}", country: Countries.name(country))},
      else: {:warn, gettext("Does not fit {$country}", country: Countries.name(country))}
  end

  defp tax_help(%{country: nil}),
    do: gettext("For a business buyer. It is printed on their invoices.")

  defp tax_help(%{country: country}),
    do:
      gettext("For a business buyer. It is printed on their invoices. {$hint}",
        hint: TaxNumber.hint(country)
      )
end
