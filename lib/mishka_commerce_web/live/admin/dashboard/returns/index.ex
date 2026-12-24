# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Returns.Index do
  @moduledoc """
  What buyers send back, `/admin/dashboard/commerce/returns` (#46).

    * **The list** is the table of `MishkaCommerce.Returns.Return` (`MishkaCommerce.Returns.Fragments.ReturnTable`), and opens with what waits
      for an answer. The button of a row says yes, or that it came back, with an Undo. Money is given on the page of the return.
    * **The numbers** over it and why things come back are `MishkaCommerce.Returns.ReturnList`.
    * **The rules** (`MishkaCommerce.Returns.RulesForm`) and **the reasons** (`MishkaCommerce.Returns.ReasonForm`) are the store's own to change.

  A master on All stores sees the store of each row, and a return is moved in its own store. The rules are of one store, so they are there once one
  is picked. A plugin's filter goes to `commerce:returns:filters`.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.returns")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.Returns.Actions.FromReturnForm
  alias MishkaCommerce.Returns.{ReasonForm, Reasons, Return, ReturnList, RulesForm}
  alias MishkaCommerceWeb.{Components, UIAdapter}
  alias MishkaCommerceWeb.Parts.Returns.{ReturnFields, ReturnMoves, ReturnTiles, ReturnWords}
  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch, Refusal, StoreName}
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Table.Web.UrlSync
  alias MishkaGervaz.Toast

  @ids %{
    table: "commerce-returns-table",
    rules: "commerce-returns-rules-form",
    reason: "commerce-returns-reason-form"
  }

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Returns"),
        site_name: StoreName.of(user.site_id),
        ids: @ids,
        chosen: nil
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.tables("returns", &numbers/1)
      |> numbers()
      |> rules()

    {:ok, new_socket}
  end

  defp numbers(%{assigns: %{current_user: user}} = socket),
    do: assign(socket, counts: ReturnList.counts(user), lately: ReturnList.lately(user))

  defp rules(%{assigns: %{current_user: %{site_id: nil}}} = socket),
    do: assign(socket, rules: nil, reasons: [])

  defp rules(%{assigns: %{current_user: %{site_id: site_id}}} = socket),
    do: assign(socket, rules: ReturnFields.rules(site_id), reasons: Reasons.every(site_id))

  @impl true
  def handle_params(params, uri, socket),
    do: {:noreply, assign(socket, :url_state, UrlSync.decode(params, uri, Return))}

  @impl true
  def handle_event("reason", %{"key" => key}, %{assigns: %{rules: %{}}} = socket) do
    {:noreply, opened(socket, Enum.find(socket.assigns.reasons, &(&1.key == key)))}
  end

  def handle_event("new_reason", _params, %{assigns: %{rules: %{}}} = socket),
    do: {:noreply, opened(socket, nil)}

  def handle_event(_another, _params, socket), do: {:noreply, socket}

  defp opened(socket, reason),
    do: socket |> assign(:chosen, reason) |> FormWindow.show(@ids.reason)

  @impl true
  def handle_info({:row_action, "next_step", %{"id" => id, "step" => "settle"}}, socket),
    do: {:noreply, push_navigate(socket, to: ReturnWords.path(id))}

  def handle_info({:row_action, "next_step", %{"id" => id, "step" => step}}, socket)
      when step in ["approve", "receive"] do
    case ReturnMoves.read(id, socket.assigns.current_user) do
      {:ok, return} ->
        {:noreply, pressed(socket, String.to_existing_atom(step), return)}

      :error ->
        {:noreply, moved(socket, id)}
    end
  end

  def handle_info({:toast_undo, {:return_undo, action, id}}, socket) do
    new_socket = ReturnMoves.undone(socket, action, id)
    {:noreply, moved(new_socket, id)}
  end

  def handle_info({:toast_undo, {:rules_undo, before}}, socket) do
    %{current_user: %{site_id: site_id} = user} = socket.assigns

    new_socket =
      case FromReturnForm.put(user, site_id, before) do
        :ok -> Toast.push(socket, :info, gettext("The rules are as they were before."))
        {:error, error} -> Toast.push(socket, :error, Refusal.sentence(error))
      end

    {:noreply, rules(new_socket)}
  end

  def handle_info({:form_saved, :create, %RulesForm{before: nil}}, socket),
    do: {:noreply, Toast.push(socket, :info, gettext("Nothing was changed."))}

  def handle_info({:form_saved, :create, %RulesForm{before: before}}, socket) do
    words = gettext("The rules are saved. They count for what is asked from now on.")
    {:noreply, saved(socket, words, undo: {:rules_undo, before})}
  end

  def handle_info({:form_saved, :create, %ReasonForm{label: label}}, socket),
    do: {:noreply, saved(socket, gettext("{$reason} is saved.", reason: label))}

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp pressed(socket, action, %{id: id} = return),
    do: socket |> ReturnMoves.press(action, return) |> moved(id)

  defp saved(socket, words, opts \\ []), do: socket |> rules() |> Toast.push(:ok, words, opts)

  defp moved(socket, id) do
    Table.touch(@ids.table, [id])
    numbers(socket)
  end

  ## The words of the page

  defp sub(%{"asked" => 0}),
    do:
      gettext(
        "Nothing waits for you. Buyers ask from the page of their order; nothing comes back without your yes."
      )

  defp sub(%{"asked" => count}) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} return waits for your answer. Buyers ask from the page of their order; nothing comes back without your yes.}}\n* {{{$count} returns wait for your answer. Buyers ask from the page of their order; nothing comes back without your yes.}}",
      count: count
    )
  end

  defp said(reason) do
    [
      reason.faulty && gettext("the store is at fault"),
      reason.own && gettext("your own"),
      reason.hidden && gettext("hidden from buyers")
    ]
    |> Enum.filter(& &1)
    |> MishkaCommerce.Helpers.Bidi.dotted()
  end
end
