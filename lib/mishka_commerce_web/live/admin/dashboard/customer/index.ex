# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Customer.Index do
  @moduledoc """
  One customer, `/admin/dashboard/commerce/customers/:id`: who they are, their store credit, their addresses,
  tags, notes and tax, what they said yes to, and what happened.

  Everything on it is read and written in the customer's own store, for a master on All stores too
  (`MishkaCmsCore.Accounts.AdminSite.acting/2`). A customer of another store, and one that never was, is the
  same "not here". One who was merged into another opens the one who stayed. The address holds the id alone.

  ## Places

    * `commerce:customer:actions` - a button of the header
    * `commerce:customer:tiles` - a number above the page
    * `commerce:customer:main` - a card of the wide column, such as their orders
    * `commerce:customer:credit` - another way to earn or spend a balance, in the card of the credit
    * `commerce:customer:timeline` - its own events, under what happened
    * `commerce:customer:side` - a card of the narrow column

  Each part is given the customer as its record.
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
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, RecordPage, Windows}
  alias MishkaCommerce.{Buyers, Events, Failure, Money}

  alias MishkaCommerce.Buyers.{
    Address,
    Customer,
    CustomerEvent,
    CustomerNote,
    MergeForm,
    StoreCredit,
    TagForm,
    TaxForm,
    TaxNumber
  }

  alias MishkaCommerceWeb.{Components, Design, Slots, UIAdapter}
  alias MishkaCommerceWeb.FieldTypes.Countries
  alias MishkaCommerceWeb.Parts.Buyers.{List, MergeWindow}
  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch}
  alias MishkaGervaz.Table.Web.Live
  alias MishkaGervaz.Toast

  @load [
    :city,
    :country,
    :has_account,
    :is_erased,
    :takes_emails,
    :credit_minor,
    :credit_currency,
    :notes_count
  ]
  @tables %{
    StoreCredit => "commerce-customer-credit",
    CustomerNote => "commerce-customer-notes",
    Address => "commerce-customer-addresses",
    CustomerEvent => "commerce-customer-history"
  }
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
        tables: @tables,
        windows: @windows
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> MergeWindow.attach()
      |> LiveSwitch.tables("customers", &heard/1)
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

  # What is not there is no failure; anything else is, and the page still says no more than that.
  defp unread({:error, %{errors: [%NotFound{} | _none]}}), do: :ok
  defp unread(:error), do: :ok

  defp unread({:error, error}),
    do: Failure.log("a customer was not read for their page", :error, error, [])

  # A text that is no id is not here either.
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

    socket
    |> assign(
      customer: customer,
      user: user,
      store: store(socket.assigns.all_sites, site_id),
      balance: Buyers.credit(customer),
      consent: consent(customer, opts),
      merged: MishkaCommerce.customers_merged_with!(customer.id, opts)
    )
    |> MergeWindow.about(customer, user)
  end

  # Named only for a master who looks at every store.
  defp store(true, site_id) do
    case SiteState.get(site_id) do
      {:ok, %{name: name}} -> name
      {:error, :not_found} -> nil
    end
  end

  defp store(_one, _site_id), do: nil

  defp consent(%{id: id}, opts),
    do: MishkaCommerce.customer_consent!(id, :email, opts ++ [not_found_error?: false])

  # Another person or a job changed something of a customer: this page reads its own again.
  defp heard(%{assigns: %{customer: nil}} = socket), do: socket

  defp heard(%{assigns: %{customer: %{id: id}}} = socket) do
    refresh_lists()
    found(socket, id)
  end

  defp refresh_lists,
    do: Enum.each(Map.values(@tables), &send_update(Live, id: &1, gervaz_refresh: true))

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

  def handle_info({:row_action, "address_change", %{"id" => id}}, socket),
    do: {:noreply, FormWindow.show(socket, @windows.address, record_id: id)}

  def handle_info({:form_saved, _mode, record}, socket),
    do: {:noreply, saved(record, again(socket))}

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

  defp saved(%TagForm{tag: tag}, socket) do
    words = gettext("\"{$tag}\" is on {$name}.", tag: tag, name: name(socket))
    Toast.push(socket, :ok, words, undo: {:untag, tag})
  end

  defp saved(%TaxForm{tax_number: nil}, socket),
    do: Toast.push(socket, :info, gettext("The tax number is removed."))

  defp saved(%TaxForm{}, socket),
    do: ok(socket, gettext("The tax number is saved. It is printed on their next invoices."))

  defp saved(%StoreCredit{amount_minor: minor}, socket) do
    words =
      case minor > 0 do
        true ->
          gettext("{$name} has {$balance} of store credit now.",
            name: name(socket),
            balance: Money.format(socket.assigns.balance)
          )

        false ->
          gettext("It is taken away. {$balance} is left.",
            balance: Money.format(socket.assigns.balance)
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
    Failure.log("a customer was not changed", :warning, error, [])

    words =
      gettext(
        "That was not saved: the customer was changed meanwhile. Look again and try once more."
      )

    socket |> again() |> Toast.push(:error, words)
  end

  defp again(%{assigns: %{customer: %{id: id}}} = socket) do
    refresh_lists()
    found(socket, id)
  end

  defp as(%{assigns: %{user: user, customer: %{site_id: site_id}}}),
    do: [actor: user, tenant: site_id]

  defp name(%{assigns: %{customer: customer}}), do: called(customer)

  ## The words of the page

  defp called(%{is_erased: true}), do: gettext("Erased customer")
  defp called(%{name: name}) when is_binary(name) and name != "", do: name
  defp called(%{email: email}), do: email

  defp since(%{inserted_at: at}), do: gettext("Here since {$day}", day: Localized.date(at))

  defp under(%{is_erased: true}), do: gettext("Erased. What is left is what the books need.")
  defp under(_customer), do: gettext("Who they are, what they have and what you know of them.")

  defp lives(%{city: nil}), do: nil
  defp lives(%{city: city, country: country}), do: "#{city}, #{Countries.name(country)}"

  defp language(%{language: nil}), do: gettext("The store's own")
  defp language(%{language: language}), do: Localized.language(language)

  defp emails(%{agreed: true} = consent), do: gettext("Yes, since {$day}.", day: said_on(consent))

  defp emails(%{agreed: false} = consent),
    do: gettext("Taken back on {$day}.", day: said_on(consent))

  defp emails(nil), do: gettext("They never said yes, so no news goes to them.")

  defp said_on(%{agreed: true, at: at}), do: Localized.date(at)
  defp said_on(%{withdrawn_at: at}), do: Localized.date(at)

  defp proof(%{agreed: true, source: source}), do: source(source)
  defp proof(_none), do: nil

  defp source(:checkout), do: gettext("At the checkout")
  defp source(:account), do: gettext("On their account page")
  defp source(:staff), do: gettext("Told to your team")
  defp source(:import), do: gettext("From a file")
  defp source(:link), do: gettext("By a link in an email")

  defp fit(%{tax_number: nil}), do: nil
  defp fit(%{country: nil}), do: nil

  defp fit(%{tax_number: number, country: country}) do
    case TaxNumber.fits?(number, country) do
      true -> {:ok, gettext("Looks right for {$country}", country: Countries.name(country))}
      false -> {:warn, gettext("Does not fit {$country}", country: Countries.name(country))}
    end
  end

  defp tax_help(%{country: nil}),
    do: gettext("For a business buyer. It is printed on their invoices.")

  defp tax_help(%{country: country}),
    do:
      gettext("For a business buyer. It is printed on their invoices. {$hint}",
        hint: TaxNumber.hint(country)
      )
end
