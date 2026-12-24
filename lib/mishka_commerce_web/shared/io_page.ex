# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.IoPage do
  @moduledoc """
  What a page needs to take its rows out as a file and bring rows in (#18), with the one form of `MishkaCommerceWeb.Shared.IoForm`:

      # in mount, after `FormWindow.attach/1`
      socket |> IoPage.attach("customers")

      # beside the list, in the slot `:filter_actions` of its table
      <IoPage.button list="customers" state={table.state} />

      # anywhere on the page
      <IoPage.window io={@io} current_user={@current_user} />

  The list is one of `MishkaCommerce.Io.Lists`, which knows its columns and whether rows can be brought in. A press asks what the list
  shows at that moment, the form opens, and what it is sent with starts a `MishkaCommerce.Io.Run`; the person is taken to its page.
  `tick/2` opens it for the ticked rows.

  A run is of one store. A master on All stores picks it in the form, which offers the columns every store has: with none left out,
  the file has the store's own fields too.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  import Phoenix.LiveView, only: [attach_hook: 4, push_navigate: 2]

  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Io.{Formats, Lists, Sources}
  alias MishkaCommerce.Store.IoRequest
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Shared.{FormWindow, IoForm, Refusal, SavedViews}
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.JS

  @page "/admin/dashboard/commerce/io/"

  @doc "Makes the page take rows of `list` out and bring them in."
  @spec attach(Phoenix.LiveView.Socket.t(), String.t()) :: Phoenix.LiveView.Socket.t()
  def attach(socket, list) do
    socket
    |> assign(:io, %{list: list, all: nil, shown: nil, filters: %{}, ids: nil})
    |> attach_hook(:commerce_io_pressed, :handle_event, &pressed/3)
    |> attach_hook(:commerce_io_sent, :handle_info, &sent/2)
  end

  @doc "The page of the run `id`, or of every run of the person."
  @spec path(String.t()) :: String.t()
  def path(id \\ ""), do: String.trim_trailing(@page <> id, "/")

  attr(:list, :string, required: true)
  attr(:state, :map, default: nil, doc: "of the table, for what its filters show")
  attr(:variant, :atom, default: :small)

  @doc "The button that opens the form."
  @spec button(map()) :: Phoenix.LiveView.Rendered.t()
  def button(assigns) do
    ~H"""
    <Components.action_button
      variant={@variant}
      icon="swap"
      phx-click={"commerce_io" |> JS.push(value: shown(@state)) |> JS.concat(IoForm.open(@list))}
      aria-haspopup="dialog"
      data-testid={"commerce-#{@list}-io"}
    >
      {words(@list)}
    </Components.action_button>
    """
  end

  defp shown(nil), do: %{shown: nil, filters: %{}}

  defp shown(state),
    do: %{shown: Shared.table_counts(state).total, filters: SavedViews.filters(state)}

  defp words(list) do
    if list |> Lists.fetch!() |> Lists.imports?(),
      do: gettext("Import / Export"),
      else: gettext("Export")
  end

  attr(:io, :map, required: true)
  attr(:current_user, :any, required: true)

  @doc "The window with the form."
  @spec window(map()) :: Phoenix.LiveView.Rendered.t()
  def window(%{io: %{list: list}, current_user: user} = assigns) do
    map = Lists.fetch!(list)

    assigns =
      assign(assigns,
        title: title(map),
        only: if(!Lists.imports?(map), do: :export),
        columns: Lists.columns(map, user.site_id),
        find_by: map.find_by(),
        formats: Formats.choices(user.site_id),
        sources: Sources.choices(list, user.site_id)
      )

    ~H"""
    <IoForm.window
      what={@io.list}
      title={@title}
      current_user={@current_user}
      only={@only}
      formats={@formats}
      sources={@sources}
      columns={@columns}
      find_by={@find_by}
      rows={(@io.ids && :ticked) || :all}
      counts={%{all: @io.all, shown: @io.shown, ticked: @io.ids && length(@io.ids)}}
    />
    """
  end

  defp title(map) do
    if Lists.imports?(map),
      do: gettext("Import and export: {$list}", list: map.label()),
      else: gettext("Export: {$list}", list: map.label())
  end

  @doc "Opens the form for the ticked rows `ids`."
  @spec tick(Phoenix.LiveView.Socket.t(), [String.t()]) :: Phoenix.LiveView.Socket.t()
  def tick(%{assigns: %{io: %{list: list} = io}} = socket, ids) do
    socket
    |> assign(:io, %{io | ids: ids, shown: nil, filters: %{}, all: all(list, socket)})
    |> FormWindow.show(IoForm.id(list))
  end

  @doc "Takes the records `ids` of `list` out as a CSV file with every column, and opens the page of the run."
  @spec export(Phoenix.LiveView.Socket.t(), String.t(), String.t(), [String.t()]) ::
          Phoenix.LiveView.Socket.t()
  def export(%{assigns: %{current_user: user}} = socket, list, site_id, ids),
    do: start(socket, %{task: :export, list: list, ids: ids}, site_id, user)

  defp pressed("commerce_io", %{"shown" => shown, "filters" => %{} = filters}, socket) do
    %{io: %{list: list} = io} = socket.assigns
    shown = if is_integer(shown) and filters != %{}, do: shown

    {:halt,
     assign(socket, :io, %{io | ids: nil, shown: shown, filters: filters, all: all(list, socket)})}
  end

  defp pressed(_another, _params, socket), do: {:cont, socket}

  defp all(_list, %{assigns: %{current_user: %{site_id: nil}}}), do: nil

  defp all(list, %{assigns: %{current_user: %{site_id: site_id} = user}}) do
    query = Lists.fetch!(list).query(%{opts: Reader.opts(user), site_id: site_id, user: user})

    query
    |> Ash.Query.unload(query.load |> Keyword.keys() |> Enum.concat(Map.keys(query.calculations)))
    |> Ash.count!()
  end

  defp sent(
         {:form_saved, :create, %IoRequest{what: list} = request},
         %{assigns: %{io: %{list: list} = io}} = socket
       ) do
    %{current_user: user} = socket.assigns
    site_id = user.site_id || request.site_id

    {:halt, start(socket, wanted(request, io, site_id, user), site_id, user)}
  end

  defp sent(_another, socket), do: {:cont, socket}

  defp start(socket, wanted, site_id, user) do
    case MishkaCommerce.start_run(wanted, Reader.acting(user, site_id)) do
      {:ok, %{id: id}} -> push_navigate(socket, to: path(id))
      {:error, error} -> Toast.push(socket, :bad, Refusal.sentence(error))
    end
  end

  defp wanted(%{task: :export} = request, %{list: list} = io, site_id, user) do
    %{
      task: :export,
      list: list,
      format: request.format,
      columns: columns(request, list, site_id, user),
      filters: if(request.rows == :shown, do: io.filters, else: %{}),
      ids: if(request.rows == :ticked, do: io.ids)
    }
  end

  defp wanted(request, %{list: list}, _site_id, _user) do
    %{
      task: :import,
      list: list,
      source: request.source,
      link: if(request.source == "link", do: request.link),
      path: request.path,
      file_name: request.file_name,
      existing: request.existing,
      find_by: request.find_by,
      as_drafts: request.as_drafts,
      try: request.try_first
    }
  end

  defp columns(%{columns: picked, keep_ids: keep_ids}, list, site_id, user) do
    map = Lists.fetch!(list)
    offered = map |> Lists.columns(user.site_id) |> Enum.map(&elem(&1, 1))
    every = map |> Lists.columns(site_id) |> Enum.map(&elem(&1, 1))
    columns = if offered -- picked == [], do: every, else: picked
    if keep_ids, do: columns, else: columns -- ["id"]
  end
end
