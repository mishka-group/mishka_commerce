# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Segments.Index do
  @moduledoc """
  The segments of a store, `/admin/dashboard/commerce/segments`: groups of buyers saved as a few conditions, and who is in
  the one that is picked (`?seg=<id>`, or the largest) right now. It asks for the customers permission, as it names buyers.

  A master on All stores sees those of every store. The list and the form are
  `MishkaCommerce.Buyers.Fragments.SegmentList`, the members `MishkaCommerce.Buyers.Fragments.MemberList`.

  The fields of `commerce:segments:fields` are in the form and in "What a segment can look at". What orders say of a
  buyer (money, groups, the last order) joins with the orders.

  Any buyer or discount may move any count, so the page reads its numbers again, at most once for a burst. While no segment
  is saved it offers two groups most stores have, each with how many are in it now.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.segments")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, Windows}
  alias MishkaCommerce.Buyers.{Segment, SegmentFields, SegmentFile, SegmentMember, Segments}
  alias MishkaCommerceWeb.{Components, SidebarMenu, UIAdapter}
  alias MishkaCommerceWeb.Parts.Buyers.{SegmentCells, SegmentWords}
  alias MishkaCommerceWeb.Parts.Offers
  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch, Refusal, StoreName}
  alias MishkaGervaz.Table.Web.Live
  alias MishkaGervaz.Toast

  @list "commerce-segments"
  @new "commerce-segment-new"
  @rename "commerce-segment-rename"
  @load [:standing, :discounts]

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Segments"),
        store: StoreName.of(user.site_id),
        list: @list,
        new: @new,
        rename: @rename,
        picked: nil,
        defaults: %{site_id: user.site_id},
        fields: SegmentFields.all(user.site_id),
        makes_discounts?: makes_discounts?(user)
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.tables(["segments", "customers", "discounts"], &counted/1)
      |> counted()

    {:ok, new_socket}
  end

  defp makes_discounts?(user) do
    AccessPermissions.match?(user, %{},
      permissions: SidebarMenu.permissions("commerce.discounts")
    )
  end

  @impl true
  def handle_params(params, _uri, socket), do: {:noreply, pick(socket, params["seg"])}

  defp pick(%{assigns: %{numbers: %{largest: %{id: id}}}} = socket, nil), do: pick(socket, id)

  defp pick(socket, id) do
    segment = find(id, socket.assigns.current_user)
    if segment && connected?(socket), do: Segments.keep(segment)
    assign(socket, :picked, segment)
  end

  defp find(id, user) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         {:ok, segment} <- read(id, user) do
      segment
    else
      _none -> nil
    end
  end

  defp read(id, %{site_id: nil} = master),
    do: MishkaCommerce.master_get_segment(id, actor: master, load: @load)

  defp read(id, %{site_id: site_id} = user),
    do: MishkaCommerce.get_segment(id, actor: user, tenant: site_id, load: @load)

  defp counted(%{assigns: %{current_user: user}} = socket),
    do: assign(socket, numbers: Segments.numbers(user), ideas: ideas(user))

  defp all_again(%{assigns: %{picked: picked}} = socket) do
    new_socket = socket |> counted() |> pick(picked && picked.id)
    for id <- drawn(new_socket.assigns), do: send_update(Live, id: id, gervaz_refresh: true)
    new_socket
  end

  defp drawn(%{picked: nil}), do: [@list]
  defp drawn(%{picked: picked}), do: [@list, members_id(picked)]

  ## The buttons

  @impl true
  def handle_event("new", params, %{assigns: %{current_user: user}} = socket) do
    idea = Enum.find(ideas(user), &(&1.key == params["idea"]))

    filled =
      if idea, do: %{name: idea.name, conditions: idea.conditions}, else: %{conditions: [%{}]}

    defaults = Map.put(filled, :site_id, user.site_id)
    new_socket = socket |> assign(:defaults, defaults) |> FormWindow.show(@new)
    {:noreply, new_socket}
  end

  def handle_event("ask_remove", %{"id" => id}, %{assigns: %{current_user: user}} = socket) do
    case find(id, user) do
      nil -> {:noreply, all_again(socket)}
      segment -> {:noreply, ask_remove(segment, socket)}
    end
  end

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  defp ask_remove(%{discounts: []} = segment, socket) do
    confirm = [
      title: gettext("Delete {$name}?", name: segment.name),
      body: gettext("Only the saved group goes. The buyers stay."),
      tone: :danger,
      confirm_label: gettext("Delete it")
    ]

    Ask.ask(socket, confirm, nil, &removed(&1, segment))
  end

  defp ask_remove(%{discounts: [first | _others]} = segment, socket) do
    words =
      gettext("{$names} is only for this segment. Change that first, then delete it.",
        names: segment.discounts |> Enum.map(& &1.name) |> Localized.list()
      )

    link =
      if socket.assigns.makes_discounts?,
        do: [navigate: Offers.List.path(first), link_label: gettext("Open the discount")],
        else: []

    Toast.push(socket, :warn, words, link)
  end

  defp removed(socket, segment) do
    case MishkaCommerce.remove_segment(segment, as(socket, segment)) do
      :ok ->
        facts = Map.take(segment, [:site_id, :name, :note, :conditions])
        words = gettext("{$name} is deleted. The buyers are still here.", name: segment.name)
        socket |> gone() |> Toast.push(:ok, words, undo: {:make_again, facts})

      {:error, error} ->
        Toast.push(socket, :error, Refusal.sentence(error))
    end
  end

  defp gone(socket) do
    socket
    |> assign(:picked, nil)
    |> all_again()
    |> push_patch(to: path(socket, "/admin/dashboard/commerce/segments"))
  end

  defp as(%{assigns: %{current_user: user}}, %{site_id: site_id}),
    do: [actor: AdminSite.acting(user, site_id), tenant: site_id]

  ## What the list and the forms tell the page

  @impl true
  def handle_info({:commerce, area, _moment, _about} = message, socket)
      when area in ["segments", "customers", "discounts"],
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &all_again/1)}

  def handle_info({:form_saved, :create, %Segment{id: id}}, socket) do
    case find(id, socket.assigns.current_user) do
      nil ->
        {:noreply, all_again(socket)}

      segment ->
        words = saved(segment.name, segment.standing.now)

        new_socket =
          socket
          |> all_again()
          |> push_patch(to: path(socket, SegmentCells.path(segment)))
          |> Toast.push(:ok, words, undo: {:unmake, id})

        {:noreply, new_socket}
    end
  end

  def handle_info({:form_saved, :update, %Segment{id: id} = segment}, socket) do
    %{name: name, note: note} = socket.assigns.picked
    words = renamed(name, segment.name)
    undo = {:rename, id, %{name: name, note: note}}
    new_socket = socket |> all_again() |> Toast.push(:ok, words, undo: undo)
    {:noreply, new_socket}
  end

  def handle_info({:toast_undo, undo}, socket) do
    case taken_back(undo, socket) do
      {:ok, socket} ->
        {:noreply, Toast.push(socket, :info, gettext("It is as it was before."))}

      {:error, error} ->
        {:noreply, Toast.push(socket, :error, Refusal.sentence(error))}
    end
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp taken_back({:unmake, id}, socket) do
    with %{} = segment <- find(id, socket.assigns.current_user),
         :ok <- MishkaCommerce.remove_segment(segment, as(socket, segment)) do
      {:ok, gone(socket)}
    else
      nil -> {:ok, gone(socket)}
      refused -> refused
    end
  end

  defp taken_back({:make_again, facts}, socket) do
    {site, facts} = Map.split(facts, [:site_id])

    with {:ok, segment} <- MishkaCommerce.create_segment(facts, as(socket, site)) do
      to = path(socket, SegmentCells.path(segment))
      new_socket = socket |> all_again() |> push_patch(to: to)
      {:ok, new_socket}
    end
  end

  defp taken_back({:rename, id, facts}, socket) do
    with %{} = segment <- find(id, socket.assigns.current_user),
         {:ok, _segment} <- MishkaCommerce.update_segment(segment, facts, as(socket, segment)) do
      {:ok, all_again(socket)}
    else
      nil -> {:ok, gone(socket)}
      refused -> refused
    end
  end

  defp renamed(same, same), do: gettext("\"{$name}\" is saved.", name: same)

  defp renamed(old, new),
    do: gettext("{$old} is called \"{$new}\" now.", old: old, new: new)

  defp saved(name, count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      0   {{"{$name}" is saved. Nobody fits right now.}}
      one {{"{$name}" is saved. {$count} buyer fits right now.}}
      *   {{"{$name}" is saved. {$count} buyers fit right now.}}\
      """,
      name: name,
      count: count
    )
  end

  ## The words of the page

  defp members_id(%{id: id}), do: "commerce-segment-members-#{id}"

  defp tiles(numbers) do
    [
      %{
        label: gettext("Segments"),
        value: Localized.number(numbers.segments),
        note: gettext("{$count} in use by a discount", count: numbers.used),
        icon: "layers",
        tone: :info,
        testid: "commerce-segments-tile-all"
      },
      %{
        label: gettext("Buyers in a segment"),
        value: Localized.number(numbers.now),
        note:
          gettext(
            ".input {$count :number}\n.match $count\none {{of {$count} buyer}}\n* {{of {$count} buyers}}",
            count: numbers.all
          ),
        icon: "users",
        tone: :ok,
        testid: "commerce-segments-tile-buyers"
      },
      %{
        label: gettext("Can be emailed"),
        value: Localized.number(numbers.mail),
        note: gettext("said yes to the newsletter"),
        icon: "mail",
        tone: :blue,
        testid: "commerce-segments-tile-mail"
      },
      largest(numbers.largest)
    ]
  end

  defp largest(nil), do: largest_tile("0", gettext("no segment is saved"))

  defp largest(%{name: name, standing: %{now: now, all: all}}) do
    note = gettext("{$name}, {$share} of all", name: name, share: SegmentCells.share(now, all))
    largest_tile(Localized.number(now), note)
  end

  defp largest_tile(value, note) do
    %{
      label: gettext("Largest segment"),
      value: value,
      note: note,
      icon: "trend",
      tone: :warn,
      testid: "commerce-segments-tile-largest"
    }
  end

  defp figures(%{standing: %{now: now, mail: mail, all: all}}) do
    [
      %{
        label: gettext("Buyers now"),
        value: Localized.number(now),
        note: gettext("{$share} of all", share: SegmentCells.share(now, all)),
        testid: "commerce-segment-now"
      },
      %{
        label: gettext("Agreed to email"),
        value: Localized.number(mail),
        note: said_no(now, now - mail),
        testid: "commerce-segment-mail"
      }
    ]
  end

  defp said_no(0, _count), do: gettext("nobody yet")
  defp said_no(_now, 0), do: gettext("everyone said yes")
  defp said_no(_now, count), do: gettext("{$count} did not", count: count)

  defp ideas(%{site_id: nil}), do: []

  defp ideas(%{site_id: site_id} = user) do
    saved =
      [actor: user, tenant: site_id]
      |> MishkaCommerce.list_segments!()
      |> Enum.map(& &1.conditions)

    ideas = Enum.reject(known_ideas(), &(&1.conditions in saved))
    counts = ideas |> Enum.map(& &1.conditions) |> Segments.counts(site_id)
    Enum.zip_with(ideas, counts, &counted(&1, &2, site_id))
  end

  defp counted(%{conditions: conditions} = idea, %{now: now}, site_id) do
    words = SegmentWords.joined(%{conditions: conditions, site_id: site_id})
    Map.merge(idea, %{now: now, words: words})
  end

  defp known_ideas do
    [
      %{
        key: "guest",
        icon: "user",
        tone: :warn,
        name: gettext("Bought as a guest"),
        text: gettext("Ask them to open an account."),
        conditions: [%{"field" => "guest", "op" => "is", "value" => "yes"}]
      },
      %{
        key: "no_mail",
        icon: "mail",
        tone: :blue,
        name: gettext("Said no to email"),
        text: gettext("Whom a newsletter does not reach."),
        conditions: [%{"field" => "mail", "op" => "is", "value" => "no"}]
      }
    ]
  end

  defp kind(%{kind: :text}), do: gettext("a word")
  defp kind(%{kind: :number}), do: gettext("a number")
  defp kind(%{kind: :money}), do: gettext("an amount of money")
  defp kind(%{kind: :none}), do: gettext("true or not")
  defp kind(%{choices: _choices}), do: gettext("one of a few answers")
end
