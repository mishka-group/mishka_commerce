# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.Chosen do
  @moduledoc """
  A form with a switch between ways, each way with fields of its own (`visible &Fields.by_postcode?/1`). A value typed in
  a way that is not chosen any more is not on the screen, so a refusal of it would stop the save without a word. Such a
  form names this save in place of `TypedPick.Submit`:

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit Chosen.Submit
      end

  What the chosen way hides is not sent, and cannot refuse. After a refused save it is in the form as it was typed, for
  who switches back.
  """

  alias MishkaGervaz.Form.Web.State

  @doc "The names of the fields the form hides as it is filled in now."
  @spec hidden(State.t()) :: [atom()]
  def hidden(%{static: %{fields: fields}} = state) do
    for %{name: name, visible: visible} when is_function(visible, 1) <- fields,
        not visible.(state),
        do: name
  end

  defmodule Save do
    @moduledoc "gervaz's own save, without the fields the form hides."

    use MishkaGervaz.Form.Web.Events.SubmitHandler

    alias MishkaCommerceWeb.FormTemplates.Chosen

    def transform_params(state, params) do
      hidden = state |> Chosen.hidden() |> Enum.map(&to_string/1)
      state |> super(params) |> Map.drop(hidden)
    end
  end

  defmodule Submit do
    @moduledoc "The save of the chosen way alone, and what was typed in the others kept."

    alias MishkaCommerceWeb.FormTemplates.{Chosen, TypedPick}
    alias MishkaGervaz.Form.Web.State
    alias Phoenix.Component
    alias Phoenix.LiveView.Socket

    @spec submit(State.t(), map(), Socket.t()) :: Socket.t()
    def submit(%{form: form, relation_options: options} = state, params, socket) do
      hidden = Chosen.hidden(state)
      {pickers, others} = Map.split(options, hidden)
      typed = form.source |> AshPhoenix.Form.params() |> Map.take(Enum.map(hidden, &to_string/1))

      state
      |> State.update(relation_options: others)
      |> TypedPick.Submit.submit(params, socket, &Chosen.Save.submit/3)
      |> Component.update(:form_state, &typed_again(&1, typed, pickers))
    end

    defp typed_again(%{form: form, relation_options: options} = state, typed, pickers) do
      %{source: %{params: params} = source} = form
      kept = %{form | source: %{source | params: Map.merge(params, typed)}}
      State.update(state, form: kept, relation_options: Map.merge(options, pickers))
    end
  end
end
