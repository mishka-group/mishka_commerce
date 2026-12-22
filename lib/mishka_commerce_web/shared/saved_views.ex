# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.SavedViews do
  @moduledoc """
  The views above every list: the ready ones of Commerce, the ones a person kept
  (`MishkaCommerce.Store.SavedView`), and "Save this view". A press sets the list's filters, and its
  order when the view keeps one.

  A page needs three lines. In `mount`:

      socket
      |> SavedViews.attach(
        page: "orders",
        all: gettext("Every order"),
        ready: [%{name: gettext("On hold this week"), filters: %{"state" => "on_hold"}}]
      )

  above its table's rows, and once anywhere on the page:

      <:before_table :let={table}>
        <SavedViews.row views={@saved_views} state={table.state} myself={table.myself} />
      </:before_table>

      <SavedViews.window views={@saved_views} user={@current_user} />

  A ready view is `%{name: _, filters: _}` with a `:note` for its hover and a `:count`: one whose count
  is 0 is not shown. `filters` are what the list's filter form sends, all text. `ready/2` gives the
  page's ready views again, when its counts change.

  `never: ["q"]` names the filters whose value is not kept, such as a search that may hold a person's name
  or email: a view made while one is set keeps the others.

  The save window is a gervaz form in `MishkaCommerceWeb.Shared.FormWindow`, which
  `attach/2` attaches when the page did not. A view another admin shares, or takes away, shows at once
  (the `views` topic).
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  import Phoenix.LiveView, only: [attach_hook: 4, connected?: 1]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCoreWeb.Live.Admin.Windows
  alias MishkaCommerce.Failure
  alias MishkaCommerce.Store.SavedView
  alias MishkaCommerce.Topics
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Shared.FormWindow
  alias MishkaGervaz.Table.Web.State
  alias MishkaGervaz.Table.Web.State.Helpers, as: StateHelpers
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.JS

  @window "commerce-saved-view"
  @settings ["admin:dashboard:commerce:settings"]

  @typedoc "A view Commerce ships for a list."
  @type ready :: %{
          required(:name) => String.t(),
          required(:filters) => map(),
          optional(:note) => String.t(),
          optional(:count) => non_neg_integer()
        }

  @doc """
  Reads the views of the list `:page` for the page's person into `@saved_views`, and answers the row's
  and the window's events. See the moduledoc for `:all` and `:ready`.
  """
  @spec attach(Phoenix.LiveView.Socket.t(), keyword()) :: Phoenix.LiveView.Socket.t()
  def attach(%{assigns: %{current_user: user}} = socket, opts) do
    if connected?(socket), do: Topics.subscribe("views", user.site_id)

    views = %{
      page: Keyword.fetch!(opts, :page),
      all: Keyword.get_lazy(opts, :all, fn -> gettext("Everything") end),
      ready: Keyword.get(opts, :ready, []),
      never: Keyword.get(opts, :never, []),
      kept: [],
      choice: %{filters: %{}, sort: %{}}
    }

    socket
    |> with_windows()
    |> assign(:saved_views, views)
    |> read()
    |> attach_hook(:commerce_saved_views, :handle_event, &event/3)
    |> attach_hook(:commerce_saved_views, :handle_info, &heard/2)
  end

  defp with_windows(%{assigns: %{open_windows: _open}} = socket), do: socket
  defp with_windows(socket), do: Windows.attach(socket)

  @doc "Gives the list's ready views again, with new counts."
  @spec ready(Phoenix.LiveView.Socket.t(), [ready()]) :: Phoenix.LiveView.Socket.t()
  def ready(socket, ready), do: update(socket, :saved_views, &%{&1 | ready: ready})

  defp read(%{assigns: %{current_user: user, saved_views: views}} = socket),
    do: assign(socket, :saved_views, %{views | kept: kept(views.page, user)})

  defp kept(page, user) do
    page
    |> of_page(user)
    |> Enum.map(fn view ->
      %{
        id: view.id,
        record: view,
        name: view.name,
        filters: view.filters,
        sort: view.sort,
        note: note(view.scope),
        mine?: view.user_id == user.id or (view.scope == :store and may_change?(user))
      }
    end)
  end

  defp of_page(page, %{site_id: nil} = master),
    do: MishkaCommerce.master_saved_views!(page, actor: master)

  defp of_page(page, %{site_id: site_id} = user),
    do: MishkaCommerce.saved_views!(page, actor: user, tenant: site_id)

  defp may_change?(user), do: AccessPermissions.match?(user, %{}, permissions: @settings)

  defp note(:store), do: gettext("Saved for every admin of this store.")
  defp note(:mine), do: gettext("Saved by you, only you see it.")

  ## What the page hears

  defp event("commerce_view_keep", %{"filters" => filters, "sort" => sort}, socket)
       when is_map(filters) and is_map(sort) do
    {:halt, update(socket, :saved_views, &%{&1 | choice: %{filters: filters, sort: sort}})}
  end

  defp event("commerce_view_remove", %{"id" => id}, socket) when is_binary(id) do
    case Enum.find(socket.assigns.saved_views.kept, &(&1.id == id and &1.mine?)) do
      nil -> {:halt, socket}
      view -> {:halt, remove(socket, view)}
    end
  end

  defp event(_event, _params, socket), do: {:cont, socket}

  defp remove(%{assigns: %{current_user: user}} = socket, view) do
    case take_away(view.record, user) do
      :ok ->
        words =
          gettext("The view \"{$name}\" is removed. The rows stay as they are.", name: view.name)

        socket |> read() |> Toast.push(:info, words)

      {:error, reason} ->
        Failure.log("a saved view was not removed", :error, reason, [])
        Toast.push(socket, :error, gettext("The view could not be removed. Try again."))
    end
  end

  defp take_away(record, %{site_id: nil} = master),
    do: MishkaCommerce.master_remove_view(record, actor: master)

  defp take_away(record, %{site_id: site_id} = user),
    do: MishkaCommerce.remove_view(record, actor: user, tenant: site_id)

  defp heard({:form_saved, :create, %SavedView{} = view}, socket) do
    new_socket =
      socket
      |> Windows.close(@window)
      |> read()
      |> Toast.push(:success, saved_words(view))

    {:halt, new_socket}
  end

  defp heard({:commerce, "views", _moment, _about}, socket), do: {:halt, read(socket)}
  defp heard(_message, socket), do: {:cont, socket}

  defp saved_words(%{scope: :store, name: name}),
    do: gettext("The view \"{$name}\" is saved for every admin.", name: name)

  defp saved_words(%{name: name}),
    do: gettext("The view \"{$name}\" is saved, only you see it.", name: name)

  ## Drawing

  @doc "The row of views of the list whose table's `state` and `myself` the slot hands over."
  attr(:views, :map, required: true, doc: "the page's `@saved_views`")
  attr(:state, :map, required: true)
  attr(:myself, :any, required: true)

  @spec row(map()) :: Phoenix.LiveView.Rendered.t()
  def row(assigns) do
    kept = assigns.state |> filters() |> Map.drop(assigns.views.never)
    now = %{filters: kept, sort: sort(assigns.state)}
    shown = shown(assigns.views)
    on = Enum.find(shown, &fits?(&1, now))

    assigns = assign(assigns, now: now, shown: shown, on: on && on.id)

    ~H"""
    <div
      class="flex flex-wrap items-center gap-1.5 px-5 pt-3 pb-0.5 max-[980px]:px-0"
      role="group"
      aria-label={gettext("Views of this list")}
      data-testid={"commerce-#{@views.page}-views"}
    >
      <span class="text-[10.5px] font-bold uppercase tracking-[0.08em] text-[#6f6d68]">
        {gettext("Views")}
      </span>
      <span
        :for={view <- @shown}
        class={[
          "inline-flex items-center rounded-[9px] border",
          (view.id == @on && "border-[#c9c6f2] bg-[#eeedfb] text-[#4f4bcc]") ||
            "border-[#e4e2dc] bg-white text-[#3b3944]"
        ]}
      >
        <button
          type="button"
          phx-click={press(view, @now, @state, @myself)}
          title={view[:note]}
          aria-pressed={to_string(view.id == @on)}
          class="h-7 cursor-pointer border-0 bg-transparent px-2.5 text-xs font-bold text-inherit max-[640px]:h-10"
          data-testid={"commerce-#{@views.page}-view"}
        >
          {view.name}
        </button>
        <button
          :if={view[:mine?]}
          type="button"
          phx-click="commerce_view_remove"
          phx-value-id={view.id}
          aria-label={gettext("Remove the view \"{$name}\"", name: view.name)}
          title={gettext("Remove the view \"{$name}\"", name: view.name)}
          class="-ms-1.5 inline-flex h-7 w-6 cursor-pointer items-center justify-center border-0 bg-transparent p-0 text-[#6f6d68] max-[640px]:h-10 max-[640px]:w-10"
          data-testid={"commerce-#{@views.page}-view-remove"}
        >
          <Components.glyph name="x" size={11} />
        </button>
      </span>
      <button
        :if={is_nil(@on)}
        type="button"
        phx-click={keep(@now)}
        title={gettext("Keep the filters set now under a name")}
        aria-haspopup="dialog"
        class="inline-flex h-7 cursor-pointer items-center gap-1 rounded-[9px] border border-dashed border-[#c9c6f2] bg-[#faf9ff] px-2.5 text-xs font-bold text-[#4f4bcc] max-[640px]:h-10"
        data-testid={"commerce-#{@views.page}-view-save"}
      >
        <Components.glyph name="plus" size={12} />{gettext("Save this view")}
      </button>
    </div>
    """
  end

  # The choice first, so the form that the window makes starts with it.
  defp keep(now),
    do: JS.concat(JS.push("commerce_view_keep", value: now), FormWindow.open(@window))

  defp shown(%{all: all, ready: ready, kept: kept}) do
    ready =
      for {view, index} <- Enum.with_index(ready), view[:count] != 0 do
        Map.merge(%{id: "ready-#{index}", sort: %{}}, view)
      end

    [%{id: "all", name: all, filters: %{}, sort: %{}, note: gettext("No filter.")} | ready] ++
      kept
  end

  defp fits?(view, now),
    do: set(view.filters) == now.filters and set(view.sort) == now.sort

  defp press(view, now, state, myself) do
    filter = JS.push("filter", value: view.filters, target: myself)

    case order(view, now, state) do
      nil -> filter
      order -> JS.push(filter, "sort_by", value: order, target: myself)
    end
  end

  # The order a press sets: the view's own, or the list's first one when the reader changed it.
  defp order(%{sort: sort}, %{sort: sort}, _state), do: nil

  defp order(%{sort: sort}, _now, state) when sort == %{},
    do: state |> first_sort() |> order_map()

  defp order(%{sort: sort}, _now, _state), do: sort

  @doc "The values of a list's filters as its filter form sends them, without the empty and the fixed ones."
  @spec filters(map()) :: map()
  def filters(state), do: state |> State.reader_filter_values() |> set()

  defp set(values) do
    for {name, value} <- values, value = text(value), into: %{}, do: {to_string(name), value}
  end

  defp text(value) when value in [nil, "", []] or value == %{}, do: nil
  defp text(value) when is_binary(value), do: value
  defp text(value) when is_list(value), do: Enum.map(value, &to_string/1)
  defp text(value) when is_struct(value), do: to_string(value)

  defp text(%{} = pair) do
    case set(pair) do
      empty when empty == %{} -> nil
      set -> set
    end
  end

  defp text(value), do: to_string(value)

  defp sort(state) do
    case List.first(state.sort_fields || []) do
      nil -> %{}
      now -> if now == first_sort(state), do: %{}, else: order_map(now)
    end
  end

  defp first_sort(%{static: static}),
    do: static.config |> StateHelpers.get_default_sort(static.columns) |> List.first()

  defp order_map(nil), do: nil

  defp order_map({column, order}),
    do: %{"column" => to_string(column), "order" => to_string(order)}

  @doc "The window that asks for the view's name and who sees it. Once on a page."
  attr(:views, :map, required: true, doc: "the page's `@saved_views`")
  attr(:user, :any, required: true)

  @spec window(map()) :: Phoenix.LiveView.Rendered.t()
  def window(assigns) do
    assigns =
      assign(assigns,
        id: @window,
        resource: SavedView,
        defaults: Map.merge(assigns.views.choice, %{page: assigns.views.page, scope: :mine})
      )

    ~H"""
    <.live_component
      module={FormWindow}
      id={@id}
      resource={@resource}
      current_user={@user}
      defaults={@defaults}
      title={gettext("Save this view")}
      sub={
        gettext(
          "The filters set now become one press. It shows the rows that fit at that moment, not a copy of them."
        )
      }
      icon="filter"
      width={520}
      save={gettext("Save the view")}
    />
    """
  end
end
