# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.Validation do
  @moduledoc """
  A change of the product editor's form: what the browser posted goes into the rows the server holds
  (`MishkaCommerceWeb.Parts.Catalogue.Editor.Draft.merge/2`), and what cannot be read is said at its cell.

  A whole draft, made by a press (`MishkaCommerceWeb.Parts.Catalogue.Editor.Events`), comes as `{:whole, draft}`, which no
  browser can send.

  Each change is told to the page as `{:editor_typed, id, fields}`, `nil` while nothing differs from what is saved, so it
  can keep a copy (`MishkaCommerce.Catalogue.KeptEdit`).
  """

  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Check, Draft, Held}
  alias MishkaGervaz.Form.Web.Events.ValidationHandler.Default
  alias MishkaGervaz.Form.Web.State
  alias Phoenix.LiveView.Socket

  defdelegate build_errors(form), to: Default

  @doc "The form's own check of what was posted, with the rows of the draft and what is wrong in them."
  @spec validate(State.t(), map(), Socket.t(), map() | nil, list() | nil) :: Socket.t()
  def validate(state, params, socket, forced \\ nil, target \\ nil) do
    typed = Map.get(params, "form", params)
    draft = put(typed["draft"], Draft.held(state))
    given = Map.merge(typed, %{"draft" => draft, "content" => nil, "goes_to" => nil})

    state
    |> Default.validate(%{"form" => given}, socket, forced, target)
    |> checked(draft)
    |> told()
  end

  defp put({:whole, draft}, _held), do: draft
  defp put(typed, held), do: Draft.merge(held, typed)

  defp checked(%{assigns: %{form_state: state}} = socket, draft) do
    moment = if state.failed_saves > 0, do: :save, else: :typing
    wrong = Check.mistakes(draft, Held.about(state), moment)
    errors = state.errors |> Map.drop(Check.boxes()) |> Map.merge(wrong)
    new_state = state |> State.update(errors: errors) |> TypedPick.refuse()
    Phoenix.Component.assign(socket, :form_state, new_state)
  end

  defp told(%{assigns: %{form_state: state}} = socket) do
    send(self(), {:editor_typed, state.static.id, if(state.dirty?, do: Held.fields(state))})
    socket
  end
end
