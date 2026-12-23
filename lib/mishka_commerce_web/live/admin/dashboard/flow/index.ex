# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Flow.Index do
  @moduledoc """
  The steps the orders of one store go through, `/admin/dashboard/commerce/flow`.

    * The cards are the steps with the orders that wait at each (`MishkaCommerce.Orders.FlowRow`). A press opens one under
      them, and the address keeps it: `?step=<key>`.
    * A step is renamed, given to somebody else or shown to the buyer; one of the store's own is added, moved and deleted
      too, each with an Undo (`MishkaCommerceWeb.Parts.Orders.FlowMoves`).
    * How the flow does is measured each hour (`MishkaCommerce.Orders.FlowStep`), so the page adds nothing up over the orders.

  A plugin adds a step with `MishkaCommerce.Plugin.FlowStep`. What a step starts is the part of Automation, and the places a step shows are
  linked once their pages are there (`MishkaCommerceWeb.Shared.Pages`).
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.flow")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, Windows}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Orders.{FlowRow, FlowStep}
  alias MishkaCommerceWeb.{Components, Design, UIAdapter}
  alias MishkaCommerceWeb.Parts.Orders.{FlowEntry, FlowMoves, FlowWords}
  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch, Pages, StoreName, StorePick}
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @path "/admin/dashboard/commerce/flow"
  @table "commerce-flow-steps"
  @windows %{add: "commerce-flow-add", edit: "commerce-flow-edit"}
  @facts [:name, :who, :target_hours]

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Order flow"),
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        table: @table,
        windows: @windows,
        asked: nil
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.tables(["orders", "plugins", "store"], &refresh/1)
      |> read()

    {:ok, new_socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    new_socket = socket |> assign(:asked, params["step"]) |> open()
    {:noreply, new_socket}
  end

  defp read(%{assigns: %{site_id: nil}} = socket), do: assign(socket, store?: false, step: nil)

  defp read(%{assigns: %{site_id: site_id, current_user: user}} = socket) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{currency: _currency}} ->
        scope = Reader.opts(user)

        socket
        |> assign(
          store?: true,
          steps: MishkaCommerce.flow_steps!(scope),
          report: MishkaCommerce.flow_report!(scope)
        )
        |> open()

      _no_store ->
        assign(socket, store?: false, step: nil)
    end
  end

  defp open(%{assigns: %{store?: true, steps: steps, asked: asked} = assigns} = socket) do
    step = Enum.find(steps, &(&1.key == asked)) || busiest(assigns)
    assign(socket, step: step, place: Enum.find_index(steps, &(&1.id == step.id)))
  end

  defp open(socket), do: socket

  defp busiest(%{steps: steps, report: %{waiting: waiting}}),
    do: steps |> Enum.drop(-1) |> Enum.max_by(&(waiting[&1.key] || 0))

  @impl true
  def handle_event("step_open", %{"key" => key}, socket), do: {:noreply, go(socket, key)}

  def handle_event("step_sees", _params, %{assigns: %{step: step}} = socket) do
    new_socket = step |> FlowMoves.show(scope(socket)) |> done(socket)
    {:noreply, new_socket}
  end

  def handle_event("step_first_name", _params, %{assigns: %{step: step}} = socket) do
    new_socket = step |> FlowMoves.first_name(scope(socket)) |> done(socket)
    {:noreply, new_socket}
  end

  def handle_event("step_move", %{"to" => to}, %{assigns: %{step: step}} = socket),
    do: {:noreply, move(socket, step, String.to_integer(to))}

  def handle_event("step_remove", _params, %{assigns: assigns} = socket) do
    %{step: %{id: id} = step, steps: steps, place: place, report: report} = assigns
    [before, next] = for at <- [place - 1, place + 1], do: Enum.at(steps, at)
    question = FlowMoves.ask_remove(step, before, next, report.waiting[step.key] || 0)
    {:noreply, Ask.ask(socket, question, nil, "step_remove_now", %{"id" => id})}
  end

  def handle_event("step_remove_now", %{"id" => id}, %{assigns: %{steps: steps}} = socket) do
    new_socket =
      case Enum.find(steps, &(&1.id == id)) do
        nil -> refresh(socket)
        step -> step |> FlowMoves.remove(scope(socket)) |> done(socket)
      end

    {:noreply, new_socket}
  end

  defp move(%{assigns: %{steps: steps}} = socket, step, to),
    do: step |> FlowMoves.move(steps, to, scope(socket)) |> done(socket)

  defp done({:ok, words, undo}, socket),
    do: socket |> refresh() |> Toast.push(:ok, words, undo: undo)

  defp done({:error, words}, socket), do: socket |> refresh() |> Toast.push(:error, words)

  defp go(socket, key),
    do: push_patch(socket, to: path(socket, "#{@path}?#{URI.encode_query(step: key)}"))

  defp scope(%{assigns: %{current_user: user}}), do: Reader.opts(user)

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @path)}

  def handle_info({:row_action, "move", %{"id" => id, "to" => to}}, socket) do
    case Enum.find(socket.assigns.steps, &(&1.id == id)) do
      nil -> {:noreply, refresh(socket)}
      step -> {:noreply, move(socket, step, to)}
    end
  end

  def handle_info({:form_saved, :create, %FlowStep{key: key} = step}, socket) do
    words =
      gettext("{$step} is a step of {$store} now.",
        step: name(step),
        store: socket.assigns.site_name
      )

    new_socket = socket |> refresh() |> Toast.push(:ok, words) |> go(key)
    {:noreply, new_socket}
  end

  def handle_info(
        {:form_saved, :update, %FlowStep{id: id} = step},
        %{assigns: %{steps: steps}} = socket
      ) do
    before = Enum.find(steps, &(&1.id == id))
    undo = before && {:flow, id, {:facts, Map.take(before, @facts)}}
    words = gettext("{$step} is saved.", step: name(step))
    new_socket = socket |> refresh() |> Toast.push(:ok, words, undo: undo)
    {:noreply, new_socket}
  end

  def handle_info({:toast_undo, undo}, socket) do
    new_socket =
      case FlowMoves.take_back(undo, scope(socket)) do
        :ok -> socket |> refresh() |> Toast.push(:info, gettext("It is as it was before."))
        {:error, words} -> socket |> refresh() |> Toast.push(:error, words)
      end

    {:noreply, new_socket}
  end

  def handle_info({:commerce, _area, _moment, _about} = message, socket),
    do: {:noreply, LivePage.heard_row(socket, message, %{}, &refresh/1)}

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp name(%{name: "" <> name}), do: name
  defp name(%{first_name: "" <> name}), do: name
  defp name(%{key: key}), do: MishkaCommerce.Orders.Flow.first_name(key)

  defp refresh(socket) do
    new_socket = read(socket)
    if new_socket.assigns.store?, do: send_update(Table, id: @table, gervaz_refresh: true)
    new_socket
  end

  ## The words of the page

  defp said_of(%{store?: false}), do: gettext("The steps an order goes through, for each store.")

  defp said_of(%{steps: steps, site_name: store}) do
    gettext(
      "An order of {$store} goes through {$steps}. Rename them and add your own. A plugin adds steps too, and every store keeps its own flow.",
      store: store,
      steps: FlowWords.steps(length(steps))
    )
  end

  defp stats(%{steps: steps, report: %{waiting: waiting}} = assigns) do
    middle = steps |> Enum.drop(1) |> Enum.drop(-1)
    count = Enum.sum_by(middle, &(waiting[&1.key] || 0))
    most = Enum.max_by(middle, &(waiting[&1.key] || 0))

    [
      %{
        label: gettext("Steps"),
        value: FlowWords.number(length(steps)),
        note: kinds_said(Enum.frequencies_by(steps, & &1.kind)),
        icon: "route",
        testid: "commerce-flow-stat-steps"
      },
      %{
        label: gettext("Paid, not delivered yet"),
        value: FlowWords.number(count),
        note: most_said(waiting[most.key] || 0, most),
        icon: "box",
        tone: :warn,
        testid: "commerce-flow-stat-waiting"
      },
      %{
        label: whole_way(assigns),
        value: took(List.last(steps).age_seconds),
        note: target_said(steps),
        icon: "clock",
        tone: :ok,
        testid: "commerce-flow-stat-time"
      }
    ]
  end

  defp kinds_said(count) do
    gettext("{$core} of the core, {$plugin} of a plugin, {$store} of the store",
      core: FlowWords.number(count[:core] || 0),
      plugin: FlowWords.number(count[:plugin] || 0),
      store: FlowWords.number(count[:store] || 0)
    )
  end

  defp most_said(0, _step), do: gettext("nothing waits now")

  defp most_said(count, %{label: name}) do
    gettext("{$count} of them after {$step}, the most",
      count: FlowWords.number(count),
      step: name
    )
  end

  defp whole_way(%{steps: steps}) do
    gettext("{$first} to {$last}", first: hd(steps).label, last: List.last(steps).label)
  end

  defp took(nil), do: gettext("Not known")
  defp took(seconds), do: FlowWords.took(seconds)

  defp target_said(steps) do
    case Enum.sum_by(steps, & &1.target_hours) do
      0 -> gettext("no target")
      hours -> gettext("the target is {$time}", time: FlowWords.took(hours * 3_600))
    end
  end

  defp legend do
    for kind <- [:core, :plugin, :store] do
      {word, about} = FlowWords.source(kind)
      %{kind: kind, about: about, pill: Design.pill(FlowEntry.tone(kind), word)}
    end
  end

  defp real(%{took_seconds: nil}),
    do: {gettext("Not known"), gettext("no order went through yet")}

  defp real(%{took_seconds: seconds, target_hours: 0}),
    do: {FlowWords.took(seconds), gettext("no target to compare")}

  defp real(%{took_seconds: seconds} = step) do
    if late?(step),
      do: {FlowWords.took(seconds), gettext("over the target")},
      else: {FlowWords.took(seconds), gettext("inside the target")}
  end

  defp late?(%{took_seconds: seconds, target_hours: hours})
       when is_integer(seconds) and hours > 0,
       do: seconds > hours * 3_600

  defp late?(_no_target), do: false

  defp here(%{steps: steps, step: step, report: report}) do
    cond do
      step.id == List.last(steps).id ->
        {gettext("Arrived"), FlowWords.orders(report.arrived), gettext("the last 30 days")}

      step.key == "placed" ->
        {gettext("Wait for the money"), FlowWords.orders(report.waiting["placed"] || 0),
         gettext("placed and not paid")}

      true ->
        {gettext("Wait here now"), FlowWords.orders(report.waiting[step.key] || 0),
         gettext("for the next step")}
    end
  end

  defp facts(%{step: step} = assigns) do
    {real, about} = real(step)
    {label, count, note} = here(assigns)

    [
      {gettext("Who does it"), FlowWords.who(step.who), gettext("named on the order")},
      {gettext("Target"), FlowWords.target(step.target_hours),
       gettext("for an order to reach it")},
      {gettext("Really takes"), real, about},
      {label, count, note}
    ]
  end

  defp times([_placed | waited_for]) do
    for %{key: key, label: name, target_hours: hours, took_seconds: took} = step <- waited_for do
      target = hours * 3_600
      scale = Enum.max([took || 0, target, 1]) * 1.18

      %{
        key: key,
        name: name,
        value: took || 0,
        max: scale,
        mark: if(hours > 0, do: round(target / scale * 100)),
        tone: if(late?(step), do: :warn, else: :ok),
        real: if(took, do: FlowWords.took(took), else: gettext("No order yet")),
        target: FlowWords.target(hours)
      }
    end
  end

  defp slowest(steps) do
    steps
    |> Enum.filter(&late?/1)
    |> Enum.max_by(&(&1.took_seconds / (&1.target_hours * 3_600)), fn -> nil end)
  end

  defp tip(nil, steps) do
    case steps
         |> Enum.filter(& &1.took_seconds)
         |> Enum.max_by(& &1.took_seconds, fn -> nil end) do
      nil ->
        gettext("No order went through the steps in the last 30 days.")

      %{label: name, took_seconds: seconds} ->
        gettext("Every step is inside its target. The longest wait is for {$step}: {$time}.",
          step: name,
          time: FlowWords.took(seconds)
        )
    end
  end

  defp tip(%{label: name, took_seconds: seconds, target_hours: hours}, _steps) do
    gettext(
      "{$step} takes {$time}, and its target is {$target}. Give the step more time, or ask who does it what holds it up.",
      step: name,
      time: FlowWords.took(seconds),
      target: FlowWords.took(hours * 3_600)
    )
  end

  defp seen(steps), do: Enum.filter(steps, & &1.buyer_sees)

  defp followed(steps) do
    for {%{label: name}, at} <- Enum.with_index(seen(steps)),
        do: %{label: name, state: if(at == 0, do: :now, else: :next)}
  end

  defp defaults(%{site_id: site_id, step: step, steps: steps}) do
    [last, before | _earlier] = Enum.reverse(steps)
    after_key = if step.key == last.key, do: before.key, else: step.key
    after_key = if after_key == "placed", do: "paid", else: after_key
    %{site_id: site_id, after: after_key, who: "packing", target_hours: 4}
  end

  defp edit_sub(%{kind: :store}, store), do: gettext("A step {$store} added.", store: store)

  defp edit_sub(%{kind: :plugin}, _store),
    do: gettext("A step of a plugin. The name, the team and the target are yours to set.")

  defp edit_sub(_core, _store),
    do: gettext("A step of the core. The name, the team and the target are yours to set.")
end
