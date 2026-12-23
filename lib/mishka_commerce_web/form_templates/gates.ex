# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.Gates do
  @moduledoc """
  Who sees which part of a form, in one place. Every form template of Commerce, and the Review step, goes
  through it, so a form never shows in one look what it hides in another.

  | Gate | Whose rule |
  |---|---|
  | the form itself in its mode (`access`) | gervaz: the form is `:denied` and nothing is drawn |
  | a group or a field that is `restricted` or not `visible` | `MishkaGervaz.Helpers.accessible?/2` |
  | a field of another mode (`show_on`) | `MishkaGervaz.Form.Web.State.Helpers.drawn?/2` |
  | a step: the groups it names, each under its own gate | `groups_for_step/3` of the same module |
  | a field that waits for another (`depends_on`) | shown once the other holds something |
  | a `:hidden` field | never a line to read |
  | a field an Ash field policy forbids, or one that was not loaded | here: it is not drawn at all. A `virtual` field is an argument of the action, so it is drawn beside a relation of its name |

  A gate that closes keeps the value on the server: what is not drawn is in no part of the page.
  """

  alias MishkaGervaz.Form.Templates.Standard
  alias MishkaGervaz.Form.Web.State.Helpers, as: StateHelpers
  alias MishkaGervaz.Helpers

  @doc "gervaz's Standard template, which has the other gates itself, with the forbidden fields left out."
  @spec standard(map()) :: Phoenix.LiveView.Rendered.t()
  def standard(assigns), do: assigns |> close() |> Standard.render()

  @doc """
  The `assigns` of a template, with each field its reader may not see closed (`visible: false`). A field with
  `extra %{named: &MyForm.name_label/1}` gets its label from there, given the form's state: gervaz reads a label once, before
  it knows whose form it is.
  """
  @spec close(map()) :: map()
  def close(%{static: static, state: state} = assigns) do
    shut = &(&1 |> named(state) |> shut(state))

    groups =
      for group <- static.groups do
        Map.update(group, :resolved_fields, [], &Enum.map(&1, shut))
      end

    gated = %{static | groups: groups, fields: Enum.map(static.fields, shut)}
    Map.merge(assigns, %{static: gated, state: %{state | static: gated}})
  end

  defp shut(field, state),
    do: if(forbidden?(field, state), do: Map.put(field, :visible, false), else: field)

  defp named(%{ui: %{extra: %{named: named}} = ui} = field, state) when is_function(named, 1),
    do: %{field | ui: %{ui | label: named.(state)}}

  defp named(field, _state), do: field

  @doc """
  The groups the reader of a form sees, each with the fields they see in it (`:resolved_fields`), those of
  no group last under the name `:fields`. With a `step`, only the groups of that step.
  """
  @spec groups(map(), map(), atom() | nil) :: [map()]
  def groups(static, state, step \\ nil) do
    grouped = Enum.flat_map(static.groups, &Map.get(&1, :fields, []))
    rest = %{name: :fields, resolved_fields: Enum.reject(static.fields, &(&1.name in grouped))}

    named =
      if step,
        do: StateHelpers.groups_for_step(static.groups, static.steps, step),
        else: static.groups ++ [rest]

    for group <- named,
        Helpers.accessible?(group, state),
        fields = group |> Map.get(:resolved_fields, []) |> Enum.filter(&drawn?(&1, state)),
        fields != [],
        do: Map.put(group, :resolved_fields, fields)
  end

  @doc "Whether the reader of the form `state` sees `field` in it."
  @spec drawn?(map(), map()) :: boolean()
  def drawn?(field, state) do
    field.type != :hidden and StateHelpers.drawn?(field, state) and
      Helpers.accessible?(field, state) and not forbidden?(field, state) and
      not waiting?(field, state)
  end

  defp forbidden?(%{name: name} = field, %{form: %Phoenix.HTML.Form{data: %{} = record}}) do
    case Map.get(record, name) do
      %Ash.ForbiddenField{} -> true
      %Ash.NotLoaded{} -> field[:virtual] != true
      _value -> false
    end
  end

  defp forbidden?(_field, _not_loaded_yet), do: false

  defp waiting?(%{depends_on: parent}, %{form: %Phoenix.HTML.Form{} = form})
       when not is_nil(parent),
       do: Phoenix.HTML.Form.input_value(form, parent) in [nil, "", []]

  defp waiting?(_field, _state), do: false
end
