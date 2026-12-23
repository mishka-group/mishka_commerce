# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.TypedPick do
  @moduledoc """
  What a person types into a search picker and does not pick from its list. The stock picker drops it, so a form
  would save the old choice, or none, and say it is saved. Here a text that is exactly one of the choices, in
  whatever letters, is taken as that choice, and anything else is refused on the field until something is picked.

  Every form with a field in `mode :search` or `:search_multi` names the three handlers:

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
      end

  A form with handlers of its own calls `close/3`, `settle/2`, `untaken/1` and `refuse/1` in them, as the product editor does;
  its `relation` handler is then asked to `select` what was typed whole.

  The text that was not taken is kept with the options of the field (`:untaken`), stays in the box, and goes as
  the picker is opened again, a choice is made or the pick is cleared.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  import Phoenix.Component, only: [assign: 3]

  alias MishkaCmsCore.Localized
  alias MishkaGervaz.Form.Web.Events
  alias MishkaGervaz.Form.Web.Events.RelationHandler
  alias MishkaGervaz.Form.Web.State

  @doc "Closes the list of `field`, and settles what was typed and not picked."
  @spec close(map(), State.t(), Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def close(params, state, socket) do
    with {:ok, name, field} <- RelationHandler.get_field(params, state),
         %{dropdown_open?: true, search_term: typed} when is_binary(typed) and typed != "" <-
           RelationHandler.get_current_opts(state, name) do
      case choice(field, state, typed) do
        {label, value} -> pick(field, label, value, state, socket)
        nil -> keep(name, String.trim(typed), params, state, socket)
      end
    else
      _nothing_typed -> stock("close_dropdown", params, state, socket)
    end
  end

  defp choice(field, state, typed) do
    case RelationHandler.relation_loader(state).search_options(field, state, String.trim(typed)) do
      {:ok, options, _more?} ->
        options
        |> Enum.flat_map(&flat/1)
        |> Enum.filter(fn {label, value} -> same?(label, typed) or same?(value, typed) end)
        |> only()

      {:error, _unread} ->
        nil
    end
  end

  defp flat({_group, options}) when is_list(options), do: options
  defp flat({label, value}), do: [{label, value}]
  defp flat(value), do: [{value, value}]

  defp only([choice]), do: choice
  defp only(_none_or_many), do: nil

  defp same?(one, other), do: plain(one) == plain(other)

  defp plain(text),
    do: text |> to_string() |> Localized.unmark() |> String.trim() |> String.downcase()

  # One more of a picker that takes many, beside those it has.
  defp pick(%{mode: :search_multi, name: name}, label, value, state, socket) do
    params = %{"filter" => to_string(name), "id" => to_string(value), "label" => label}
    picked? = to_string(value) in RelationHandler.get_current_selected_list(state, name)
    new_socket = if picked?, do: socket, else: stock("toggle", params, state, socket)
    stock("close_dropdown", params, new_socket.assigns.form_state, new_socket)
  end

  defp pick(%{name: name}, label, value, state, socket) do
    params = %{"filter" => to_string(name), "id" => to_string(value), "label" => label}

    {:noreply, new_socket} =
      Events.relation_handler(state).handle("select", params, state, socket)

    new_socket
  end

  defp keep(name, typed, params, state, socket) do
    closed = stock("close_dropdown", params, state, socket)
    %{relation_options: options} = now = closed.assigns.form_state
    kept = Map.merge(options[name], %{untaken: typed, search_term: typed})

    refused =
      now
      |> State.update(relation_options: Map.put(options, name, kept), dirty?: true)
      |> refuse()

    assign(closed, :form_state, refused)
  end

  defp stock(action, params, state, socket) do
    {:noreply, new_socket} = RelationHandler.do_handle(action, params, state, socket)
    new_socket
  end

  @doc "Settles every picker of the form that is still open."
  @spec settle(State.t(), Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def settle(%{relation_options: options} = state, socket) do
    open = for {name, %{dropdown_open?: true}} <- options, do: to_string(name)

    Enum.reduce(open, assign(socket, :form_state, state), fn name, socket ->
      close(%{"filter" => name}, socket.assigns.form_state, socket)
    end)
  end

  @doc "What was typed and is no choice, by the name of its field."
  @spec untaken(State.t()) :: %{atom() => String.t()}
  def untaken(%{relation_options: options}),
    do: for({name, %{untaken: typed}} <- options, into: %{}, do: {name, typed})

  @doc "The form with the refusal of each such text on its field."
  @spec refuse(State.t()) :: State.t()
  def refuse(state) do
    refusals = Map.new(untaken(state), fn {name, typed} -> {name, [said(typed)]} end)
    State.update(state, errors: Map.merge(state.errors, refusals))
  end

  defp said(typed),
    do: gettext("\"{$typed}\" is not in the list. Pick one from it.", typed: typed)

  defmodule Relation do
    @moduledoc "The picker's own events: a list that closes settles what was typed."

    use MishkaGervaz.Form.Web.Events.RelationHandler

    alias MishkaCommerceWeb.FormTemplates.TypedPick

    @impl true
    def handle("close_dropdown", params, state, socket),
      do: {:noreply, TypedPick.close(params, state, socket)}

    def handle(action, params, state, socket), do: super(action, params, state, socket)
  end

  defmodule Validation do
    @moduledoc "A change of another field keeps the refusal of a picker."

    alias MishkaCommerceWeb.FormTemplates.TypedPick
    alias MishkaGervaz.Form.Web.Events.ValidationHandler.Default
    alias Phoenix.LiveView.Socket

    defdelegate build_errors(form), to: Default

    @doc "The form's own check, and then the refusals of its pickers on top."
    @spec validate(State.t(), map(), Socket.t(), map() | nil, list() | nil) :: Socket.t()
    def validate(state, params, socket, errors \\ nil, target \\ nil) do
      checked = Default.validate(state, params, socket, errors, target)
      Phoenix.Component.update(checked, :form_state, &TypedPick.refuse/1)
    end
  end

  defmodule Submit do
    @moduledoc "A save with a text in a picker that is no choice is refused, and nothing is written."

    alias MishkaCommerceWeb.FormTemplates.TypedPick
    alias MishkaGervaz.Form.Web.Events.SubmitHandler.Default
    alias Phoenix.LiveView.Socket

    @doc "The form's own save (`save`, gervaz's when none is given), once every picker still open is settled."
    @spec submit(State.t(), map(), Socket.t(), (State.t(), map(), Socket.t() -> Socket.t())) ::
            Socket.t()
    def submit(state, params, socket, save \\ &Default.submit/3) do
      settled = TypedPick.settle(state, socket)
      now = settled.assigns.form_state

      case TypedPick.untaken(now) do
        none when none == %{} ->
          save.(now, params, settled)

        _typed ->
          refused = %{TypedPick.refuse(now) | failed_saves: now.failed_saves + 1}
          Phoenix.Component.assign(settled, :form_state, refused)
      end
    end
  end
end
