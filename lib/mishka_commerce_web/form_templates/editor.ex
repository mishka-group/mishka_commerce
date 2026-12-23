# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.Editor do
  @moduledoc """
  The form of the product editor. The page places its groups (the `:body` slot) and says itself what stopped a save, so
  gervaz's own list of errors is not drawn.

  After the form stand the small forms of the boxes that add something to it: the next value of an option, and the amounts to
  set for every variant. Enter in one of them does what its button does, and never saves the product.

  Their boxes stand on the page with `form={id}`, and an unseen button empties them once they are sent.
  """

  use MishkaGervaz.Form.Behaviours.Template
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FormTemplates.Gates
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.Draft
  alias MishkaCommerceWeb.UIAdapter
  alias Phoenix.LiveView.JS

  @impl true
  def name, do: :commerce_editor

  @impl true
  def label, do: gettext("Product editor")

  @impl true
  def icon, do: "edit"

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :options, Draft.held(assigns.state)["options"])

    ~H"""
    <div data-role="commerce-form-editor" class="[&_[data-role=gervaz-form-errors]]:hidden">
      {Gates.standard(assigns)}
      <.beside
        :for={%{"key" => key} <- @options}
        id={"#{@static.id}-value-#{key}"}
        fields={%{"op" => "value_add", "key" => key}}
        myself={@myself}
      />
      <.beside
        :for={%{"key" => key} <- @options}
        id={"#{@static.id}-names-#{key}"}
        fields={%{}}
        myself={@myself}
        submit="typing"
      />
      <.beside id={"#{@static.id}-apply"} fields={%{"op" => "apply"}} myself={@myself} />
    </div>
    """
  end

  defp beside(assigns) do
    assigns =
      assign_new(assigns, :submit, fn %{id: id, myself: myself} ->
        "editor" |> JS.push(target: myself) |> JS.dispatch("click", to: "##{id}-empty")
      end)

    ~H"""
    <form
      id={@id}
      hidden
      phx-change="typing"
      phx-target={@myself}
      phx-submit={@submit}
    >
      <UIAdapter.hidden_input :for={{name, value} <- @fields} name={name} value={value} />
      <button type="reset" id={@id <> "-empty"}></button>
    </form>
    """
  end
end
