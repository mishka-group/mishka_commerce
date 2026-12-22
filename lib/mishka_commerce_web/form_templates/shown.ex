# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.Shown do
  @moduledoc """
  What a field of a gervaz form holds, in words: "Yes" for a switch that is on, the label of a chosen option,
  a day as the reader writes it. The Read template, the Review step and "somebody changed this meanwhile"
  (`MishkaCommerceWeb.FormTemplates.Meanwhile`) all say a value the same way.

  A field type of its own says its value itself with `shown(value, field, state)`, which returns text, or
  `nil` when there is nothing. A secret is never written: only whether one is kept.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaGervaz.Helpers

  @chosen [:select, :choice_cards, :segmented, :combobox, :multi_select]

  @doc """
  The drawn fields of a form (`MishkaCommerceWeb.FormTemplates.Gates.groups/3`) as the rows of `MishkaCommerceWeb.UIAdapter.facts/1`: the
  label and the words for what the form holds, "Not set" for nothing.
  """
  @spec rows([map()], map()) :: [map()]
  def rows(fields, %{form: form} = state) do
    for field <- fields, Map.get(field, :virtual) != true do
      text = text(field, Phoenix.HTML.Form.input_value(form, field.name), state)

      %{
        key: field.name,
        label: Helpers.get_ui_label(field),
        value: text || gettext("Not set"),
        empty: is_nil(text)
      }
    end
  end

  @doc "The words for `value` of `field` in the form `state`, or `nil` when it holds nothing."
  @spec text(map(), term(), map()) :: String.t() | nil
  def text(%{type: type}, value, _state) when type in [:toggle, :checkbox],
    do: if(value in [true, "true"], do: gettext("On"), else: gettext("Off"))

  def text(_field, value, _state) when value in [nil, "", []] or value == %{}, do: nil

  def text(%{type: type} = field, value, state) do
    cond do
      Helpers.exports?(type, :shown, 3) -> type.shown(value, field, state)
      secret?(field, state) -> gettext("Set, not shown")
      type in @chosen -> chosen(field, value, state)
      type == :relation -> picked(field, value, state)
      true -> written(value)
    end
  end

  # A password, and every attribute its resource calls `sensitive? true`, whatever the field is.
  defp secret?(%{type: :password}, _state), do: true

  defp secret?(%{name: name}, %{static: %{resource: resource}}),
    do: match?(%{sensitive?: true}, Ash.Resource.Info.attribute(resource, name))

  defp secret?(_field, _state), do: false

  defp chosen(field, values, state) when is_list(values),
    do: values |> Enum.map(&chosen(field, &1, state)) |> Localized.list()

  defp chosen(field, value, state) do
    field
    |> options(state)
    |> Enum.find_value(written(value), &(&1.value == to_string(value) && &1.label))
  end

  defp options(%{options: read}, state) when is_function(read, 1),
    do: state |> read.() |> Helpers.choice_options()

  defp options(%{options: options}, _state),
    do: options |> Helpers.resolve_translated_options() |> ungrouped() |> Helpers.choice_options()

  defp ungrouped(options) do
    Enum.flat_map(options, fn
      {_group, [_ | _] = grouped} -> grouped
      option -> [option]
    end)
  end

  defp picked(field, values, state) do
    labels =
      for {label, value} <- get_in(state.relation_options, [field.name, :selected_options]) || [],
          into: %{},
          do: {to_string(value), to_string(label)}

    values
    |> List.wrap()
    |> Enum.map(&Map.get(labels, to_string(&1), to_string(&1)))
    |> Localized.list()
  end

  defp written(value) when is_binary(value), do: value
  defp written(true), do: gettext("Yes")
  defp written(false), do: gettext("No")
  defp written(%Date{} = date), do: Localized.date(date)

  defp written(%struct{} = at) when struct in [DateTime, NaiveDateTime],
    do: Localized.datetime(at)

  defp written(%Time{} = time), do: Localized.time(time)

  defp written(value) when is_number(value) or is_struct(value, Decimal),
    do: Localized.number(value)

  defp written(value) when is_atom(value), do: Helpers.humanize(value)

  defp written(values) when is_list(values),
    do: values |> Enum.map(&written/1) |> Localized.list()

  defp written(%{} = map) when not is_struct(map) do
    map
    |> Enum.sort()
    |> Enum.map(fn {key, value} -> "#{key}: #{written(value)}" end)
    |> Localized.list()
  end

  defp written(value), do: to_string(value)
end
