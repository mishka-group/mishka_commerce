# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.FormWindow do
  @moduledoc """
  A gervaz form in a window, the way every form of the Commerce admin opens. The window is always on the page;
  the form in it is made when it opens.

      <button phx-click={FormWindow.open("commerce-orders-note")}>...</button>

      <.live_component
        module={FormWindow}
        id="commerce-orders-note"
        resource={MishkaCommerce.Orders.Note}
        current_user={@current_user}
        title={gettext("Write a note")}
        icon="edit"
      />

  and the page's `mount` ends in `socket |> Windows.attach() |> FormWindow.attach()`.

  What a form gets by it:

    * **Each opening starts afresh**: the form is a new one, and reads its record again. So nothing typed
      before a "Discard" comes back, and a change made elsewhere since the page loaded is in it.
    * **Closing asks first** while the form holds changes: the close button, Escape, the backdrop and Cancel
      alike (`MishkaCmsCoreWeb.Live.Admin.Windows`).
    * **A save closes it** (`attach/1`), and the keyboard goes back to the button that opened it.
    * **It names the record it holds.** On a page where another record can be chosen, the button that was pressed may be
      from before that choice. So a title that names the record is a function of it, `title={&gettext("Change {$name}",
      name: &1.label)}` with `load={[:label]}`, and is asked of the record the window opened with. Any other press on the
      chosen record sends its id for the same reason
    * **Cancel and Save in its foot**, always in reach, 44px high on a phone. A wizard keeps its own Back and
      Next in the form instead.

  ## Assigns

    * `resource`, `current_user` - the form's
    * `record_id` - the record to change; without one the form makes a new record. A page with many rows gives
      it as the window opens instead: `open(id, record_id: row.id)`
    * `title`, `sub`, `icon`, `tone` - the head of the window. The first two may be functions of the record it holds
    * `load` - what those two read of the record
    * `new` - the title while there is no record yet, for a window that both adds and changes one
    * `width` - of the window in pixels (560)
    * `room` - the least height of its body in pixels, for a form of one picker: the list opens inside the body, which is
      otherwise as low as the one field
    * `save`, `saving` - the words of the button, and while it saves ("Save", "Saving…")
    * `note` - a line at the start of the foot
    * `defaults`, `preload_aliases`, `url_state` - as `MishkaGervaz.Form.Web.Live` takes them
    * `:body` - a slot drawn in place of the form's groups, given the form, as gervaz's own is. In a form of
      the Split template it is the live preview
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCoreWeb.Live.Admin.Windows
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.FormTemplates.Confirm
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo
  alias MishkaGervaz.UIAdapters.Tailwind
  alias Phoenix.LiveView.JS

  @passed [:defaults, :url_state]

  @doc "What a button runs to open the window `id`, for the record `record_id` if it is given."
  def open(id, opts \\ []) do
    "open"
    |> JS.push(target: "#" <> host(id), value: Map.new(opts))
    |> Windows.opened(id)
    |> Tailwind.show_window(id)
  end

  @doc """
  Opens the window `id` from the page's own process, for what reaches the page as a message, such as a bulk action:

      def handle_info({:buyers_picked, :tag, customers}, socket),
        do: {:noreply, socket |> assign(:picked, customers) |> FormWindow.show(@tag)}

  The browser does not know which button that was, so the keyboard is not given back to it. A row's own button is
  `MishkaCommerceWeb.Templates.Actions.Opens`, which opens the window itself.
  """
  @spec show(Phoenix.LiveView.Socket.t(), String.t(), String.t() | nil) ::
          Phoenix.LiveView.Socket.t()
  def show(socket, id, record_id \\ nil) do
    Phoenix.LiveView.send_update(__MODULE__, id: id, start_with: record_id)
    Windows.open(socket, id)
  end

  @doc """
  Makes the page close an open form window once its form is saved or cancelled. The page still gets the
  form's `{:form_saved, mode, record}` and `{:form_cancelled, resource}`.
  """
  @spec attach(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def attach(socket),
    do: Phoenix.LiveView.attach_hook(socket, :commerce_form_windows, :handle_info, &heard/2)

  defp heard({:form_saved, _mode, _record}, socket), do: {:cont, close_open(socket)}
  defp heard({:form_cancelled, _resource}, socket), do: {:cont, close_open(socket)}
  defp heard(_message, socket), do: {:cont, socket}

  defp close_open(%{assigns: %{open_windows: open}} = socket),
    do: Enum.reduce(open, socket, &Windows.close(&2, &1))

  @impl true
  def mount(socket) do
    {:ok,
     assign(socket,
       round: 0,
       record_id: nil,
       held: nil,
       new: nil,
       load: [],
       sub: nil,
       icon: nil,
       tone: :info,
       width: nil,
       room: nil,
       save: nil,
       saving: nil,
       note: nil,
       body: []
     )}
  end

  @impl true
  def update(%{start_with: record_id}, socket), do: {:ok, start_over(socket, record_id)}

  def update(assigns, socket) do
    new_socket = assign(socket, assigns)
    %{resource: resource} = new_socket.assigns

    {:ok,
     assign(new_socket,
       confirm?: FormInfo.mishka_gervaz_form_presentation_template(resource) == {:ok, Confirm},
       foot?: FormInfo.mishka_gervaz_form_layout_mode(resource) != {:ok, :wizard}
     )}
  end

  @impl true
  def handle_event("open", params, socket),
    do: {:noreply, start_over(socket, params["record_id"])}

  defp start_over(socket, record_id) do
    id = record_id || socket.assigns.record_id

    socket
    |> update(:round, &(&1 + 1))
    |> assign(opened_with: id, held: held(id, socket.assigns))
  end

  defp held("" <> id, %{title: title, sub: sub} = assigns)
       when is_function(title, 1) or is_function(sub, 1) do
    %{resource: resource, current_user: user, load: load} = assigns
    action = FormInfo.action_for(resource, :read, is_nil(user.site_id))

    case Ash.get(resource, id, [action: action, load: load] ++ Reader.opts(user)) do
      {:ok, record} -> record
      {:error, _gone} -> nil
    end
  end

  defp held(_id, _assigns), do: nil

  defp said(words, held, _none) when is_function(words, 1) and not is_nil(held), do: words.(held)
  defp said(words, _held, none) when is_function(words, 1), do: none
  defp said(words, _held, _none), do: words

  defp host(id), do: id <> "-host"
  defp form_id(id, round), do: "#{id}-form-#{round}"

  defp width(nil, true), do: 440
  defp width(nil, false), do: 560
  defp width(width, _confirm?), do: width

  @impl true
  def render(assigns) do
    assigns =
      assign(assigns,
        form: form_id(assigns.id, assigns.round),
        chrome: if(assigns.confirm?, do: Confirm.chrome(), else: %{}),
        passed: Map.take(assigns, @passed)
      )

    ~H"""
    <div id={host(@id)} style={"--commerce-window: #{width(@width, @confirm?)}px"}>
      <UIAdapter.window
        id={@id}
        title={said(@title, @held, @new || gettext("Change"))}
        sub={said(@sub, @held, nil)}
        icon={@icon}
        tone={@tone}
        request_close={Windows.ask_close(@id)}
        class="sm:w-[min(var(--commerce-window),calc(100vw-48px))]"
        {@chrome}
      >
        <div
          class={@foot? && "[&_[data-role=gervaz-form-submit]]:hidden"}
          style={@room && "min-height: #{@room}px"}
          data-role="commerce-window-body"
        >
          <.live_component
            :if={@round > 0}
            module={MishkaGervaz.Form.Web.Live}
            id={@form}
            resource={@resource}
            current_user={@current_user}
            record_id={@opened_with}
            body={@body}
            notify_dirty
            {@passed}
          />
        </div>
        <:footer :if={@foot?}>
          <UIAdapter.drawer_foot note={@note}>
            <UIAdapter.button
              look={:plain}
              label={gettext("Cancel")}
              phx-click={Windows.ask_close(@id)}
              data-testid={"#{@id}-cancel"}
            />
            <UIAdapter.button
              look={if @tone in [:danger, :warn], do: :danger, else: :main}
              type="submit"
              form={@form <> "-form"}
              label={@save || gettext("Save")}
              phx-disable-with={@saving || gettext("Saving…")}
              data-testid={"#{@id}-save"}
            />
          </UIAdapter.drawer_foot>
        </:footer>
      </UIAdapter.window>
    </div>
    """
  end
end
