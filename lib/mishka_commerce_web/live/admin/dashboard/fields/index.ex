# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Fields.Index do
  @moduledoc """
  The custom fields of a store, `/admin/dashboard/commerce/fields?tab=order`.

    * **The fields** of one kind of record (`MishkaCommerce.Custom.Field`), in the order the editors ask them: added, changed, moved
      and put away. One that was put away comes back with its values, or is deleted for good.
    * **The record types** (`MishkaCommerce.Custom.RecordType`), such as a size chart, with their records in a drawer.
    * **How it looks** on a real record, for the team and for a buyer (`MishkaCommerceWeb.Parts.Custom.Preview`).
    * **The kinds** a field can be of. A plugin adds one of its own (`MishkaCommerce.Plugin.FieldKind`).

  It is for who holds `admin:dashboard:commerce:extend`. A record is read as the person who looks, so nobody sees here what they may not.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.fields")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.Custom.{Field, Kinds, RecordType, TypeRecord}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Topics
  alias MishkaCommerceWeb.{Components, UIAdapter}
  alias MishkaCommerceWeb.Parts.Custom.{FieldWords, Preview, TypeWords}
  alias MishkaCommerceWeb.Shared.{FormWindow, IoPage, Paced, Refusal, StoreName, StorePick}
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @path "/admin/dashboard/commerce/fields"
  @windows %{
    new: "commerce-fields-new",
    edit: "commerce-fields-edit",
    type: "commerce-fields-type",
    record: "commerce-fields-record",
    records: "commerce-fields-records"
  }
  @records Map.new(Field.records(), &{to_string(&1), &1})
  @undo_ms 20_000

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: Topics.subscribe(["fields", "plugins"], user.site_id)

    new_socket =
      socket
      |> assign(
        page_title: gettext("Custom fields"),
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        windows: @windows,
        record: :product,
        look_id: nil,
        kind: "text",
        type: nil,
        before: nil
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> IoPage.attach("fields")
      |> Toast.attach()
      |> Paced.attach(&refresh/1)

    {:ok, new_socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    record = Map.get(@records, params["tab"], :product)
    look_id = if record == socket.assigns.record, do: socket.assigns.look_id
    new_socket = socket |> assign(record: record, look_id: look_id) |> read()
    {:noreply, new_socket}
  end

  defp read(%{assigns: %{site_id: nil}} = socket), do: assign(socket, store?: false)

  defp read(%{assigns: %{site_id: site_id, current_user: user}} = socket) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{currency: _currency}} ->
        scope = Reader.opts(user)

        {here, away} =
          scope |> MishkaCommerce.list_fields!() |> Enum.split_with(&is_nil(&1.archived_at))

        types = MishkaCommerce.list_record_types!(scope)

        socket
        |> assign(
          store?: true,
          fields: Enum.sort_by(here, &{&1.position, &1.id}),
          away?: Enum.any?(away, &is_nil(&1.type_id)),
          types: Enum.filter(types, &is_nil(&1.archived_at)),
          types_away?: Enum.any?(types, & &1.archived_at),
          kinds: Kinds.all(site_id)
        )
        |> looked()

      _no_store ->
        assign(socket, store?: false)
    end
  end

  defp looked(%{assigns: %{record: record, look_id: id, current_user: user}} = socket),
    do: assign(socket, :look, Preview.look(record, id, user))

  defp refresh(socket) do
    new_socket = read(socket)
    if new_socket.assigns.store?, do: Paced.tables(new_socket.assigns |> tables() |> Map.values())
    new_socket
  end

  @impl true
  def handle_event("kind", %{"kind" => "record"}, socket),
    do: {:noreply, FormWindow.show(socket, @windows.type)}

  def handle_event("kind", %{"kind" => kind}, socket) do
    known = if Enum.any?(socket.assigns.kinds, &(&1.key == kind)), do: kind, else: "text"
    new_socket = socket |> assign(:kind, known) |> FormWindow.show(@windows.new)
    {:noreply, new_socket}
  end

  def handle_event("record_new", _params, %{assigns: %{type: %RecordType{}}} = socket),
    do: {:noreply, FormWindow.show(socket, @windows.record)}

  def handle_event("field_remove_now", %{"id" => id}, socket) do
    {:noreply,
     done(socket, &MishkaCommerce.get_field(id, &1), &MishkaCommerce.archive_field/2, fn field ->
       {gettext("{$name} is deleted. The records keep their values in it.", name: field.name),
        {:field_back, id}}
     end)}
  end

  def handle_event("field_erase_now", %{"id" => id}, socket) do
    {:noreply,
     done(socket, &MishkaCommerce.get_field(id, &1), &MishkaCommerce.erase_field/2, fn field ->
       {gettext("{$name} is being deleted for good, with its values.", name: field.name), nil}
     end)}
  end

  def handle_event("type_remove_now", %{"id" => id}, socket) do
    {:noreply,
     done(
       socket,
       &MishkaCommerce.get_record_type(id, &1),
       &MishkaCommerce.archive_record_type/2,
       &{gettext("{$name} is deleted, with its records.", name: &1.name), {:type_back, id}}
     )}
  end

  def handle_event(_unknown, _params, socket), do: {:noreply, socket}

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @path)}

  def handle_info({:look_at, id}, socket) do
    new_socket = socket |> assign(:look_id, id) |> looked()
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %Field{} = field}, socket) do
    said =
      gettext("{$name} is added, with the key {$key}. No record has a value yet.",
        name: field.name,
        key: field.key
      )

    new_socket =
      socket |> refresh() |> Toast.push(:ok, said, undo: {:field_off, field.id}, ms: @undo_ms)

    if field.record == socket.assigns.record,
      do: {:noreply, new_socket},
      else: {:noreply, push_patch(new_socket, to: tab(new_socket, field.record))}
  end

  def handle_info(
        {:form_saved, :update, %Field{} = field},
        %{assigns: %{before: before}} = socket
      ) do
    said =
      if before && before.id == field.id,
        do: FieldWords.changed(before, field),
        else: gettext("{$name} is saved.", name: field.name)

    new_socket = socket |> assign(:before, nil) |> refresh() |> Toast.push(:ok, said)
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %RecordType{} = type}, socket) do
    said =
      gettext("{$name} is made, with the key {$key}. Add its first record next.",
        name: type.name,
        key: type.key
      )

    {:noreply, saved(socket, said)}
  end

  def handle_info({:form_saved, :update, %RecordType{} = type}, socket),
    do: {:noreply, saved(socket, gettext("{$name} is saved.", name: type.name))}

  def handle_info({:form_saved, mode, %TypeRecord{} = record}, socket) do
    said =
      if mode == :create,
        do:
          gettext("{$name} is added to {$type}. It can be picked now.",
            name: record.name,
            type: socket.assigns.type.name
          ),
        else: gettext("{$name} is saved, and shows wherever it is picked.", name: record.name)

    {:noreply, saved(socket, said)}
  end

  def handle_info({:row_action, "field_edit", %{"id" => id}}, socket) do
    before = Enum.find(socket.assigns.fields, &(&1.id == id))
    {:noreply, assign(socket, :before, before)}
  end

  def handle_info({:row_action, "field_up", %{"id" => id}}, socket),
    do: {:noreply, move(socket, id, -1)}

  def handle_info({:row_action, "field_down", %{"id" => id}}, socket),
    do: {:noreply, move(socket, id, 1)}

  def handle_info({:row_action, "field_remove", %{"id" => id}}, socket) do
    read = &MishkaCommerce.get_field(id, [load: [:filled]] ++ &1)
    {:noreply, asked(socket, read, "field_remove_now", &FieldWords.ask_archive/1)}
  end

  def handle_info({:row_action, "field_erase", %{"id" => id}}, socket) do
    read = &MishkaCommerce.get_field(id, [load: [:filled]] ++ &1)
    {:noreply, asked(socket, read, "field_erase_now", &FieldWords.ask_erase/1)}
  end

  def handle_info({:row_action, "type_remove", %{"id" => id}}, socket) do
    read = &MishkaCommerce.get_record_type(id, [load: [:used]] ++ &1)
    {:noreply, asked(socket, read, "type_remove_now", &TypeWords.ask/1)}
  end

  def handle_info({:row_action, "field_restore", %{"id" => id}}, socket),
    do: {:noreply, field_back(socket, id)}

  def handle_info({:row_action, "type_restore", %{"id" => id}}, socket),
    do: {:noreply, type_back(socket, id)}

  def handle_info({:row_action, "type_records", %{"id" => id}}, socket) do
    new_socket = socket |> picked(id) |> Windows.open(@windows.records, :drawer)
    {:noreply, new_socket}
  end

  def handle_info({:row_action, "record_new", %{"id" => id}}, socket) do
    new_socket = socket |> picked(id) |> FormWindow.show(@windows.record)
    {:noreply, new_socket}
  end

  def handle_info({:row_action, "record_edit", %{"id" => id}}, socket),
    do: {:noreply, FormWindow.show(socket, @windows.record, id)}

  def handle_info({:row_action, "record_remove", %{"id" => id}}, socket) do
    {:noreply,
     done(
       socket,
       &MishkaCommerce.get_type_record(id, &1),
       &MishkaCommerce.archive_type_record/2,
       &{gettext("{$name} is deleted. Who picked it shows nothing in its place.", name: &1.name),
        {:record_back, id}}
     )}
  end

  def handle_info({:row_action, "record_restore", %{"id" => id}}, socket),
    do: {:noreply, record_back(socket, id)}

  def handle_info({:toast_undo, {:field_off, id}}, socket) do
    {:noreply,
     done(
       socket,
       &MishkaCommerce.get_field(id, &1),
       &MishkaCommerce.archive_field/2,
       &{gettext("{$name} is taken back.", name: &1.name), nil}
     )}
  end

  def handle_info({:toast_undo, {:field_back, id}}, socket),
    do: {:noreply, field_back(socket, id)}

  def handle_info({:toast_undo, {:type_back, id}}, socket), do: {:noreply, type_back(socket, id)}

  def handle_info({:toast_undo, {:record_back, id}}, socket),
    do: {:noreply, record_back(socket, id)}

  def handle_info({:toast_undo, {:field_move, id, to}}, socket),
    do:
      {:noreply, placed(socket, id, to, &gettext("{$name} is back in its place.", name: &1.name))}

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp picked(socket, type_id),
    do: assign(socket, :type, Enum.find(socket.assigns.types, &(&1.id == type_id)))

  defp field_back(socket, id) do
    done(
      socket,
      &MishkaCommerce.get_field(id, &1),
      &MishkaCommerce.restore_field/2,
      &{gettext("{$name} is back, with the values the records kept.", name: &1.name), nil}
    )
  end

  defp type_back(socket, id) do
    done(
      socket,
      &MishkaCommerce.get_record_type(id, &1),
      &MishkaCommerce.restore_record_type/2,
      &{gettext("{$name} is back, with its records and who picked them.", name: &1.name), nil}
    )
  end

  defp record_back(socket, id) do
    done(
      socket,
      &MishkaCommerce.get_type_record(id, &1),
      &MishkaCommerce.restore_type_record/2,
      &{gettext("{$name} is back wherever it was picked.", name: &1.name), nil}
    )
  end

  defp move(%{assigns: %{fields: fields, record: record}} = socket, id, by) do
    list = Enum.filter(fields, &(&1.record == record))
    at = Enum.find_index(list, &(&1.id == id))
    to = at && at + by
    neighbour = if to && to >= 0, do: Enum.at(list, to)

    cond do
      at == nil -> refresh(socket)
      neighbour == nil -> Toast.push(socket, :info, at_the_end(Enum.at(list, at), by))
      true -> placed(socket, id, to, &moved(&1, neighbour, by), {:field_move, id, at})
    end
  end

  defp at_the_end(field, -1),
    do: gettext("{$name} is the first field already, so it cannot go higher.", name: field.name)

  defp at_the_end(field, _down),
    do: gettext("{$name} is the last field already, so it cannot go lower.", name: field.name)

  defp moved(field, neighbour, -1) do
    gettext("{$name} now stands before {$other}, here and in the editor.",
      name: field.name,
      other: neighbour.name
    )
  end

  defp moved(field, neighbour, _down) do
    gettext("{$name} now stands after {$other}, here and in the editor.",
      name: field.name,
      other: neighbour.name
    )
  end

  defp placed(socket, id, to, said, undo \\ nil) do
    done(
      socket,
      &MishkaCommerce.get_field(id, &1),
      &MishkaCommerce.move_field(&1, to, &2),
      &{said.(&1), undo}
    )
  end

  defp asked(socket, read, run, question) do
    case read.(Reader.opts(socket.assigns.current_user)) do
      {:ok, record} -> Ask.ask(socket, question.(record), nil, run, %{"id" => record.id})
      {:error, error} -> failed(socket, error)
    end
  end

  defp done(socket, read, change, said) do
    scope = Reader.opts(socket.assigns.current_user)

    with {:ok, record} <- read.(scope), {:ok, _changed} <- change.(record, scope) do
      {words, undo} = said.(record)
      socket |> refresh() |> Toast.push(:ok, words, undo: undo, ms: @undo_ms)
    else
      {:error, error} -> failed(socket, error)
    end
  end

  defp saved(socket, said), do: socket |> refresh() |> Toast.push(:ok, said)

  defp failed(socket, error),
    do: socket |> refresh() |> Toast.push(:error, Refusal.sentence(error))

  defp tab(socket, record), do: path(socket, "#{@path}?tab=#{record}")

  defp tabs(socket, fields) do
    counts = Enum.frequencies_by(fields, & &1.record)

    for {record, label} <- FieldWords.records() do
      %{value: record, label: label, count: counts[record], patch: tab(socket, record)}
    end
  end

  defp tables(%{record: record, type: type}) do
    %{
      fields: "commerce-fields-list-#{record}",
      types: "commerce-fields-type-list",
      away: "commerce-fields-away",
      types_away: "commerce-fields-types-away",
      records: "commerce-fields-record-list-#{type && type.id}"
    }
  end

  defp of(fields, record), do: Enum.filter(fields, &(&1.record == record))

  defp said(%{store?: true} = assigns) do
    gettext(
      "Extra fields on the records of {$store}: {$count} now. Each one has a key that never changes, so the API, imports, emails and the page builder can use it.",
      store: assigns.site_name,
      count: FieldWords.count(length(assigns.fields))
    )
  end

  defp said(_no_store), do: gettext("Extra fields on the records of a store.")

  defp stats(%{fields: fields, site_id: site_id, kinds: kinds}) do
    records = fields |> Enum.uniq_by(& &1.record) |> length()
    ours = for %{plugin: "" <> _key, key: kind} <- kinds, do: kind
    brought = Enum.filter(fields, &(&1.kind in ours))

    [
      %{
        label: gettext("Fields"),
        value: Localized.number(length(fields)),
        note:
          gettext("on {$count} of {$all} kinds of record",
            count: records,
            all: length(Field.records())
          ),
        icon: "sliders",
        tone: :info,
        testid: "commerce-fields-stat-all"
      },
      %{
        label: gettext("On the shop"),
        value: Localized.number(Enum.count(fields, &(:shop in &1.places))),
        note: gettext("the buyer reads them"),
        icon: "store",
        tone: :ok,
        testid: "commerce-fields-stat-shop"
      },
      %{
        label: gettext("Translated"),
        value: Localized.number(Enum.count(fields, & &1.translated)),
        note: languages(length(Languages.site(site_id))),
        icon: "lang",
        tone: :blue,
        testid: "commerce-fields-stat-translated"
      },
      %{
        label: gettext("From plugins"),
        value: Localized.number(length(brought)),
        note:
          if(brought == [], do: gettext("all are of the store"), else: FieldWords.named(brought)),
        icon: "puzzle",
        tone: :mute,
        testid: "commerce-fields-stat-plugins"
      }
    ]
  end

  defp languages(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{a value in the one language}}
      *   {{a value in each of {$count} languages}}\
      """,
      count: count
    )
  end

  defp used(fields, kind) do
    case Enum.count(fields, &(&1.kind == kind)) do
      0 -> gettext("Not used yet")
      count -> FieldWords.count(count)
    end
  end

  defp blank(record, kind),
    do: %{record: to_string(record), kind: kind, places: ["editor", "api"]}

  defp type_blank(record) do
    on = if record in RecordType.picked_on(), do: to_string(record), else: "product"
    %{picked_on: [on], fields: [%{"name" => "", "kind" => "text"}]}
  end
end
