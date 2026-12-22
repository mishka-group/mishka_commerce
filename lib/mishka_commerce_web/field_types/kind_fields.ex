# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.KindFields do
  @moduledoc """
  What the kind of a product keeps for it (`c:MishkaCommerce.Plugin.ProductKind.editor_section/1`), drawn from the kind's own
  guarded_struct by `MishkaCommerceWeb.FieldTypes.StructFields`. A kind that keeps nothing draws nothing and saves nothing.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component

  alias MishkaCommerceWeb.FieldTypes.{Options, StructFields}
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.Held

  @doc "The options of the field: the struct of the kind that is picked in the form of `state`."
  @spec options(map()) :: keyword()
  def options(state) do
    case Held.kind_struct(state) do
      nil -> []
      struct -> StructFields.options(state, :kind_data, struct: struct)
    end
  end

  @impl true
  def render(assigns, field) do
    case Options.read(field, assigns.state) do
      [] -> ~H""
      _keeps_something -> StructFields.render(assigns, field)
    end
  end

  @impl true
  def parse_params(_value, %{options: []}), do: %{}
  def parse_params(value, config), do: StructFields.parse_params(value, config)

  @impl true
  def validate(_value, %{options: []}), do: {:ok, %{}}
  def validate(value, config), do: StructFields.validate(value, config)

  @impl true
  def default_ui, do: StructFields.default_ui()
end
