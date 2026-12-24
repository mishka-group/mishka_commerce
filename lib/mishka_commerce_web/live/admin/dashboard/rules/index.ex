# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Rules.Index do
  @moduledoc """
  What a store does by itself, `/admin/dashboard/commerce/rules?rule=<id>`.

    * **The rules of the store** (`MishkaCommerce.Custom.Rule`), each with its switch and how it ran. The chosen one is in the address,
      with its parts, its runs, and "Try it on the last orders", which counts and does nothing.
    * **The templates** (`MishkaCommerce.Custom.RuleTemplates`), which open the form filled in.
    * **The built-in switches** (`MishkaCommerce.Custom.BuiltIn`), gathered from the pages they live on.

  A store with Mishka Automation is led there for what a rule is too small for: a wait, a branch, another system.

  It is for who holds `admin:dashboard:commerce:settings`. A rule that looks at orders or customers can be made and tried by who may
  read those, and which order a run was for is told to nobody else.
  """

  use MishkaCmsCore.ExtensionLiveView
  use Gettext, backend: MishkaCmsCore.Gettext

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.rules")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Sidebar
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.Custom.{BuiltIn, Moments, Rule, RuleRun, Rules, RuleTemplates}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.{Settings, Topics}
  alias MishkaCommerceWeb.{Components, Design, UIAdapter}
  alias MishkaCommerceWeb.Parts.Custom.{RuleCard, RuleWords}
  alias MishkaCommerceWeb.Shared.{FormWindow, IoPage, Paced, Refusal, StoreName, StorePick}
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @path "/admin/dashboard/commerce/rules"
  @automation "/admin/dashboard/automation"
  @extend "/admin/dashboard/commerce/extend"
  @windows %{new: "commerce-rules-new", edit: "commerce-rules-edit"}
  @undo_ms 20_000

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: Topics.subscribe(["rules", "plugins", "store"], user.site_id)

    new_socket =
      socket
      |> assign(
        page_title: gettext("Rules"),
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        windows: @windows,
        automation: open_to(user, @automation),
        extend: open_to(user, @extend),
        picked: nil,
        tried: nil,
        before: nil,
        blank: %{}
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> IoPage.attach("rules")
      |> Toast.attach()
      |> Paced.attach(&refresh/1)

    {:ok, new_socket}
  end

  defp open_to(user, path) do
    item = Enum.find(Sidebar.collect().items, &(&1.path == path))
    if item && Sidebar.visible_to?(item, user), do: path
  end

  @impl true
  def handle_params(params, _uri, socket) do
    new_socket = socket |> assign(picked: params["rule"], tried: nil) |> read()
    {:noreply, new_socket}
  end

  defp read(%{assigns: %{site_id: nil}} = socket), do: assign(socket, store?: false)

  defp read(%{assigns: %{site_id: site_id, current_user: user, picked: picked}} = socket) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{currency: currency}} ->
        rules =
          MishkaCommerce.list_rules!([load: [:ran, :last_ran_at, :failed]] ++ Reader.opts(user))

        parts = RuleWords.parts(site_id)
        chosen = if picked, do: Enum.find(rules, &(&1.id == picked)), else: List.first(rules)

        assign(socket,
          store?: true,
          rules: rules,
          parts: parts,
          chosen: chosen,
          gone?: picked != nil and chosen == nil,
          unfit: unfit(chosen),
          templates: RuleTemplates.all(site_id, currency, parts),
          large: RuleTemplates.large(site_id, currency),
          groups: BuiltIn.groups(site_id)
        )

      _no_store ->
        assign(socket, store?: false)
    end
  end

  defp unfit(nil), do: 0
  defp unfit(rule), do: Rules.no_match(rule)

  defp refresh(socket) do
    new_socket = read(socket)

    with %{store?: true, chosen: %{} = rule} <- new_socket.assigns,
         do: Paced.tables([runs(rule)])

    new_socket
  end

  @impl true
  def handle_event("pick", %{"id" => id}, socket),
    do: {:noreply, push_patch(socket, to: to(socket, id))}

  def handle_event("new", _params, socket) do
    asks = %{"field" => "total", "op" => "over", "value" => socket.assigns.large}
    blank = %{name: "", event: "order.paid", conditions: [asks], steps: [%{"field" => "hold"}]}
    {:noreply, opened(socket, blank)}
  end

  def handle_event("template", %{"key" => key}, socket) do
    case Enum.find(socket.assigns.templates, &(&1.key == key)) do
      nil ->
        {:noreply, socket}

      template ->
        blank = Map.take(template, [:name, :event, :conditions, :steps])
        taken? = Enum.any?(socket.assigns.rules, &(&1.name == template.name))
        {:noreply, opened(socket, if(taken?, do: %{blank | name: ""}, else: blank))}
    end
  end

  def handle_event("turn", %{"id" => id, "on" => on}, socket),
    do: {:noreply, turned(socket, id, on == "true", true)}

  def handle_event("edit", %{"id" => id}, socket) do
    new_socket =
      socket |> assign(:before, one(socket, id)) |> FormWindow.show(@windows.edit, id)

    {:noreply, new_socket}
  end

  def handle_event("try", %{"id" => _id}, %{assigns: %{tried: {_rule, _found}}} = socket),
    do: {:noreply, assign(socket, :tried, nil)}

  def handle_event("try", %{"id" => id}, socket) do
    case one(socket, id) do
      nil -> {:noreply, refresh(socket)}
      rule -> {:noreply, assign(socket, :tried, {id, try_out(rule, socket.assigns)})}
    end
  end

  def handle_event("remove", %{"id" => id}, socket) do
    case one(socket, id) do
      nil -> {:noreply, refresh(socket)}
      rule -> {:noreply, Ask.ask(socket, question(rule), nil, "remove_now", %{"id" => id})}
    end
  end

  def handle_event("remove_now", %{"id" => id}, socket) do
    {:noreply,
     done(
       socket,
       id,
       &MishkaCommerce.archive_rule/2,
       &{gettext("\"{$name}\" is deleted.", name: &1.name), {:rule_back, id}}
     )}
  end

  def handle_event("setting", %{"key" => key}, socket), do: {:noreply, set(socket, key, true)}
  def handle_event(_unknown, _params, socket), do: {:noreply, socket}

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @path)}

  def handle_info({:form_saved, :create, %Rule{} = rule}, socket) do
    said =
      gettext("\"{$name}\" is on. It is checked each time this happens: {$event}.",
        name: rule.name,
        event: Moments.label(rule.event)
      )

    new_socket =
      socket
      |> Toast.push(:ok, said, undo: {:rule_off, rule.id}, ms: @undo_ms)
      |> push_patch(to: to(socket, rule.id))

    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :update, %Rule{} = rule}, %{assigns: %{before: before}} = socket) do
    said =
      if before && Enum.all?([:name, :event, :conditions, :steps], &same?(rule, before, &1)),
        do: gettext("Nothing changed in \"{$name}\".", name: rule.name),
        else:
          gettext("\"{$name}\" is saved: {$conditions}, {$steps}.",
            name: rule.name,
            conditions: RuleWords.conditions(length(rule.conditions)),
            steps: RuleWords.steps(length(rule.steps))
          )

    new_socket =
      socket |> assign(before: nil, tried: nil) |> refresh() |> Toast.push(:ok, said)

    {:noreply, new_socket}
  end

  def handle_info({:row_action, "run_again", %{"id" => id}}, socket) do
    scope = Reader.opts(socket.assigns.current_user)

    with {:ok, run} <- MishkaCommerce.get_rule_run(id, scope),
         {:ok, _run} <- MishkaCommerce.try_rule_again(run, scope) do
      said = gettext("It goes on from the step that failed.")
      new_socket = socket |> refresh() |> Toast.push(:ok, said)
      {:noreply, new_socket}
    else
      {:error, error} -> {:noreply, failed(socket, error)}
    end
  end

  def handle_info({:toast_undo, {:rule_off, id}}, socket) do
    {:noreply,
     done(
       socket,
       id,
       &MishkaCommerce.archive_rule/2,
       &{gettext("\"{$name}\" is taken back.", name: &1.name), nil}
     )}
  end

  def handle_info({:toast_undo, {:rule_back, id}}, socket) do
    {:noreply,
     done(
       socket,
       id,
       &MishkaCommerce.restore_rule/2,
       &{gettext("\"{$name}\" is back, as it was.", name: &1.name), nil}
     )}
  end

  def handle_info({:toast_undo, {:rule_turn, id, on?}}, socket),
    do: {:noreply, turned(socket, id, on?, false)}

  def handle_info({:toast_undo, {:rule_setting, key}}, socket),
    do: {:noreply, set(socket, key, false)}

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp opened(socket, blank), do: socket |> assign(:blank, blank) |> FormWindow.show(@windows.new)
  defp one(socket, id), do: Enum.find(socket.assigns.rules, &(&1.id == id))
  defp same?(rule, before, part), do: Map.fetch!(rule, part) == Map.fetch!(before, part)

  defp try_out(rule, %{site_id: site_id, current_user: user}),
    do: Rules.try_out(rule, tenant: site_id, actor: user)

  defp question(rule) do
    stops = gettext("It stops at once. What it already did to orders stays as it is.")

    [
      title: gettext("Delete the rule \"{$name}\"?", name: rule.name),
      body: stops <> " " <> RuleWords.ran(rule),
      confirm_label: gettext("Delete the rule"),
      tone: :danger
    ]
  end

  defp turned(socket, id, on?, undo?) do
    done(socket, id, &MishkaCommerce.turn_rule(&1, on?, &2), fn %{name: name} ->
      said =
        if on?,
          do: gettext("\"{$name}\" is on again.", name: name),
          else:
            gettext("\"{$name}\" is off. It does nothing until you switch it on again.",
              name: name
            )

      {said, if(undo?, do: {:rule_turn, id, not on?})}
    end)
  end

  defp set(
         %{assigns: %{groups: groups, current_user: user, site_id: site_id}} = socket,
         key,
         undo?
       ) do
    with %{label: label, page: page} <- BuiltIn.find(groups, key),
         on? = not Settings.get(key, site_id),
         {:ok, _saved} <- Settings.put(user, key, on?, site_id) do
      said =
        if on?,
          do:
            gettext("\"{$what}\" is on now, here and on the page {$page}.",
              what: label,
              page: page
            ),
          else:
            gettext("\"{$what}\" is off now, here and on the page {$page}.",
              what: label,
              page: page
            )

      undo = if undo?, do: {:rule_setting, key}
      socket |> refresh() |> Toast.push(:ok, said, undo: undo, ms: @undo_ms)
    else
      nil -> socket
      {:error, error} -> failed(socket, error)
    end
  end

  defp done(socket, id, change, said) do
    scope = Reader.opts(socket.assigns.current_user)

    with {:ok, rule} <- MishkaCommerce.get_rule(id, scope),
         {:ok, _changed} <- change.(rule, scope) do
      {words, undo} = said.(rule)
      socket |> refresh() |> Toast.push(:ok, words, undo: undo, ms: @undo_ms)
    else
      {:error, error} -> failed(socket, error)
    end
  end

  defp failed(socket, error),
    do: socket |> refresh() |> Toast.push(:error, Refusal.sentence(error))

  defp to(socket, id), do: path(socket, "#{@path}?rule=#{id}")
  defp runs(%{id: id}), do: "commerce-rules-runs-#{id}"
  defp on(rows), do: Enum.count(rows, & &1.on)
  defp switches(groups), do: Enum.flat_map(groups, & &1.rows)

  defp pill(%{on: true}), do: Design.pill(:ok, gettext("On"))
  defp pill(_off), do: Design.pill(:mute, gettext("Off"))

  defp on_of(rows),
    do: gettext("{$on} of {$all} on", on: on(rows), all: length(rows))

  defp try_words(%{event: event}) do
    if Moments.subject(event) == :order,
      do: gettext("Try it on the last orders"),
      else: gettext("Try it on the products")
  end

  defp said(%{store?: true, rules: rules, groups: groups, site_name: store}) do
    built = switches(groups)

    gettext(
      "Everything {$store} does by itself, in one place: {$on} of {$all} built-in switches are on, and {$own}.",
      store: store,
      on: on(built),
      all: length(built),
      own: own(rules)
    )
  end

  defp said(_no_store), do: gettext("Everything a store does by itself, in one place.")

  defp own([]), do: gettext("it has no rule of its own yet")

  defp own(rules) do
    gettext(
      """
      .input {$all :number}
      .match $all
      one {{{$on} of its one rule}}
      *   {{{$on} of its own {$all} rules}}\
      """,
      on: on(rules),
      all: length(rules)
    )
  end

  defp stats(%{rules: rules, groups: groups}) do
    built = switches(groups)
    ran = Enum.sum_by(rules, & &1.ran)

    latest =
      rules
      |> Enum.filter(& &1.last_ran_at)
      |> Enum.max_by(& &1.last_ran_at, DateTime, fn -> nil end)

    [
      %{
        label: gettext("Rules on"),
        value: Localized.number(on(rules) + on(built)),
        note: gettext("of {$all}, built in and your own", all: length(rules) + length(built)),
        icon: "check",
        tone: :ok,
        testid: "commerce-rules-stat-on"
      },
      %{
        label: gettext("Your own rules on"),
        value: Localized.number(on(rules)),
        note:
          if(rules == [],
            do: gettext("none made yet"),
            else: gettext("of {$all} you made", all: length(rules))
          ),
        icon: "edit",
        tone: :info,
        testid: "commerce-rules-stat-own"
      },
      %{
        label: gettext("Your rules ran"),
        value: Localized.number(ran),
        note: gettext("times in 30 days"),
        icon: "bolt",
        tone: :warn,
        testid: "commerce-rules-stat-ran"
      },
      %{
        label: gettext("Latest run"),
        value: if(latest, do: Localized.ago(latest.last_ran_at), else: gettext("None yet")),
        note: if(latest, do: latest.name, else: gettext("no rule of yours ran yet")),
        icon: "clock",
        tone: :mute,
        testid: "commerce-rules-stat-latest"
      }
    ]
  end
end
