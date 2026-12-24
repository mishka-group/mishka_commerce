# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Customers.Index do
  @moduledoc """
  Everyone who bought from a store or was added by its staff, `/admin/dashboard/commerce/customers`.

  A master on All stores sees the customers of every store with a store column, and picks the store as they add
  one. The list is `MishkaCommerce.Buyers.Fragments.CustomerList`.

  ## Places

    * `commerce:customers:tiles` - a number above the list, a `stat_tile/1`
    * `commerce:customers:groups` - a group of customers above the list

  The page holds what it says of a person in its memory alone: the search is not in the address, and a saved
  view does not keep it.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.customers")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, Windows}
  alias MishkaCommerce.{Buyers, Events, Failure}
  alias MishkaCommerce.Buyers.{Customer, MergeForm, Segments, TagForm}
  alias MishkaCommerceWeb.{Components, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Buyers.{List, MergeWindow}
  alias MishkaCommerceWeb.Shared.{FormWindow, IoPage, LiveSwitch, SavedViews, StoreName}
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Web.Live
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.JS

  @list "commerce-customers"
  @add "commerce-customer-add"
  @tag "commerce-customers-tag"

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Customers"),
        store: StoreName.of(user.site_id),
        list: @list,
        add: @add,
        tag: @tag,
        picked: [],
        merges: 0
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> IoPage.attach("customers")
      |> Toast.attach()
      |> MergeWindow.attach()
      |> SavedViews.attach(
        page: "customers",
        all: gettext("Everyone"),
        never: ["q"],
        ready: [
          %{
            name: gettext("Take emails"),
            filters: %{"mail" => "yes"},
            note: gettext("Everybody a newsletter can reach.")
          },
          %{
            name: gettext("With store credit"),
            filters: %{"credit" => "yes", "order" => "credit"},
            note: gettext("Only who has some to spend at the checkout, the most on top.")
          }
        ]
      )
      |> LiveSwitch.tables(["customers", "segments"], &numbers/1)
      |> numbers()

    {:ok, new_socket}
  end

  defp numbers(%{assigns: %{current_user: user}} = socket),
    do: assign(socket, tiles: user |> Buyers.numbers() |> tiles(), segments: Segments.saved(user))

  defp tiles(%{all: all, new: new, mail: mail}) do
    [
      %{
        label: gettext("Customers"),
        value: Localized.number(all),
        note: gettext("{$count} new in 30 days", count: new),
        icon: "users",
        tone: :info,
        testid: "commerce-customers-tile-all"
      },
      %{
        label: gettext("Take emails"),
        value: Localized.number(mail / max(all, 1), format: :percent),
        note: gettext("said yes to the newsletter"),
        icon: "mail",
        tone: :blue,
        testid: "commerce-customers-tile-mail"
      }
    ]
  end

  ## What the list and the forms tell the page

  # Credit, an address or an answer changes the row of a customer too, and says so on the same topic.
  @impl true
  def handle_info({:commerce, "customers", _moment, _about} = message, socket),
    do: {:noreply, LiveSwitch.heard_line(socket, message, @list, &numbers/1)}

  def handle_info({:commerce, "segments", _moment, _about} = message, socket),
    do: {:noreply, LivePage.heard_row(socket, message, %{}, &numbers/1)}

  def handle_info({:buyers_picked, _what, []}, socket),
    do: {:noreply, Toast.push(socket, :info, gettext("They are not on the list any more."))}

  def handle_info({:buyers_picked, :tag, customers}, socket) do
    new_socket = socket |> assign(:picked, customers) |> FormWindow.show(@tag)
    {:noreply, new_socket}
  end

  def handle_info({:buyers_picked, :merge, [one, other]}, socket),
    do: {:noreply, merge(socket, one, other)}

  # The rows were read again as the reader: one of the two may be gone since it was picked.
  def handle_info({:buyers_picked, :merge, _not_two}, socket),
    do: {:noreply, Toast.push(socket, :info, gettext("Pick the two that are one person."))}

  def handle_info({:form_saved, :create, %Customer{} = customer}, socket) do
    words = gettext("{$name} is a customer now.", name: customer.name)
    link = [navigate: List.path(customer), link_label: gettext("Open")]
    new_socket = socket |> numbers() |> Toast.push(:ok, words, link)
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %TagForm{tag: tag, tagged_ids: ids}}, socket) do
    Live.touch(@list, ids)

    undo = %{tag: tag, customers: Enum.filter(socket.assigns.picked, &(&1.id in ids))}
    {:noreply, Toast.push(socket, :ok, tagged(tag, length(ids)), undo: {:untag, undo})}
  end

  def handle_info({:form_saved, :create, %MergeForm{kept_id: id}}, socket) do
    link = [navigate: List.path(id), link_label: gettext("Open")]
    words = gettext("The two are one customer now.")
    said = socket |> numbers() |> Toast.push(:ok, words, link)
    {:noreply, update(said, :merges, &(&1 + 1))}
  end

  def handle_info({:toast_undo, {:untag, %{tag: tag, customers: customers}}}, socket) do
    %{current_user: user} = socket.assigns

    failed =
      for customer <- customers,
          {:error, error} <- [MishkaCommerce.untag_customer(customer, tag, as(customer, user))],
          do: error

    Live.touch(@list, Enum.map(customers, & &1.id))
    {:noreply, untagged(socket, failed)}
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  # Only the browser can clear the picks of a gervaz table, so each merge draws an element that does it once.
  defp pick_none(table),
    do: JS.push("clear_selection", target: table) |> Shared.uncheck_all(@list)

  defp as(%{site_id: site_id}, user), do: [actor: user, tenant: site_id]

  defp untagged(socket, []), do: Toast.push(socket, :info, gettext("The tag is off again."))

  defp untagged(socket, [error | _others]) do
    Failure.log("a tag was not taken off again", :error, error, [])
    Toast.push(socket, :error, gettext("The tag could not be taken off everybody. Try again."))
  end

  defp tagged(tag, count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{"{$tag}" is on {$count} customer now.}}
      *   {{"{$tag}" is on {$count} customers now.}}\
      """,
      tag: tag,
      count: count
    )
  end

  defp merge(socket, %{site_id: site_id} = one, %{site_id: site_id} = other) do
    if one.is_erased or other.is_erased do
      words =
        gettext("An erased person cannot be merged: there is no name or email left to keep.")

      Toast.push(socket, :warn, words)
    else
      user = AdminSite.acting(socket.assigns.current_user, site_id)
      socket |> MergeWindow.both(one, other, user) |> FormWindow.show(MergeWindow.id())
    end
  end

  defp merge(socket, _one, _other) do
    words =
      gettext(
        "These two are buyers of different stores. A customer belongs to one store, so they stay two."
      )

    Toast.push(socket, :warn, words)
  end

  defp segments_words(0), do: gettext("Segments")

  defp segments_words(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} segment}}\n* {{{$count} segments}}",
      count: count
    )
  end
end
