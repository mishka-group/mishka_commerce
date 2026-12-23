# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Conditions do
  @moduledoc """
  What a group that fills itself is made of, whatever it is a group of: a list of conditions, each
  `%{"field" => "tag", "op" => "has", "value" => "Studio"}` as `MishkaCommerceWeb.FieldTypes.RuleRows` makes them.
  A segment (`MishkaCommerce.Buyers.SegmentFields`) and a collection (`MishkaCommerce.Catalogue.CollectionFields`) name their
  fields and what each comes to; the rest is here once.

  A field is a map:

      %{key: "tag", label: "Tag", kind: :text, ops: [{"has the tag", "has"}], icon: "tag", leads: :op}

  as the form's rows take it, with an `icon` for a list of them, and `leads: :op` when a sentence begins with its way to
  compare and leaves the label out. A plugin's also has `plugin: true`.

  A condition whose field is not here any more, whose plugin is off, or that fails, holds for nothing: a group is never
  open to everything by mistake.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  import Ash.Expr
  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.{Amount, Failure, Plugins}
  alias MishkaCommerce.Conditions.Condition

  @doc "What can be asked in a store, with what its plugins add at the end."
  @callback all(site_id :: String.t() | nil) :: [map()]

  @doc "The condition as an Ash expression over the rows that are asked."
  @callback holds(condition :: map(), site_id :: String.t()) :: term()

  @doc "What the plugins of `contract` let a store ask. One that raises is left out, so the page still opens."
  @spec plugins(module(), String.t() | nil) :: [map()]
  def plugins(_contract, nil), do: []

  def plugins(contract, site_id) do
    for plugin <- Plugins.all(contract, site_id),
        {:ok, %{kind: _kind} = asks} <- [Failure.guarded(plugin, :asks, [site_id])] do
      info = plugin.info()

      Map.merge(
        %{icon: "puzzle"},
        Map.merge(asks, %{key: info.key, label: info.label, plugin: true})
      )
    end
  end

  @doc """
  What the condition of a plugin's field comes to over `resource`, `false` when nobody can say. A number reaches the plugin
  as one type, an integer or, for a field with `decimals`, a `Decimal` (`MishkaCommerce.Conditions.Condition.number/2`), and an
  amount as a `Money`.
  """
  @spec of_plugin(module(), module(), map(), String.t()) :: term()
  def of_plugin(contract, resource, %{"field" => key} = condition, site_id) do
    with {:ok, plugin} <- Plugins.fetch(contract, key, site_id),
         {:ok, asks} <- Failure.guarded(plugin, :asks, [site_id]),
         {:ok, expression} <-
           Failure.guarded(plugin, :holds, [
             condition["op"],
             handed(asks, condition["value"]),
             site_id
           ]),
         %{valid?: true} <- Ash.Query.filter(resource, ^expression) do
      expression
    else
      _off_failed_or_no_question -> expr(false)
    end
  end

  defp handed(%{kind: :number} = asks, value), do: Condition.number(asks, value)
  defp handed(%{kind: :money}, value), do: Amount.held(value)
  defp handed(_asks, value), do: value

  @doc "Every one of `conditions` as one expression, or with `:any` at least one. No condition holds for nothing."
  @spec joined([map()], module(), String.t(), :all | :any) :: term()
  def joined(conditions, fields, site_id, match \\ :all)
  def joined([], _fields, _site_id, _match), do: expr(false)

  def joined(conditions, fields, site_id, match) do
    conditions
    |> Enum.map(&fields.holds(&1, site_id))
    |> Enum.reduce(fn
      condition, before when match == :any -> expr(^before or ^condition)
      condition, before -> expr(^before and ^condition)
    end)
  end

  @doc """
  The sentence of what is wrong with the conditions, or nil: each names one of `fields`, a way to compare and a value
  of its kind, and none is there twice.
  """
  @spec problem([map()], [map()]) :: String.t() | nil
  def problem(conditions, fields) do
    cond do
      not Enum.all?(conditions, &fits?(&1, field(fields, &1))) ->
        dgettext_noop("errors", "A condition needs another look.")

      Enum.uniq(conditions) != conditions ->
        dgettext_noop("errors", "The same condition is there twice.")

      true ->
        nil
    end
  end

  defp fits?(_condition, nil), do: false

  defp fits?(condition, asks),
    do: condition |> Map.put("asks", asks) |> Condition.builder() |> elem(0) == :ok

  @doc "The field of `fields` a condition is of, or nil."
  @spec field([map()], map()) :: map() | nil
  def field(fields, %{"field" => key}), do: Enum.find(fields, &(&1.key == key))
  def field(_fields, _none), do: nil

  @doc "A condition in words: \"Price is under $40\"."
  @spec words(map(), [map()]) :: String.t()
  def words(condition, fields) do
    case field(fields, condition) do
      nil ->
        gettext("Something its plugin looked at, and the plugin is off")

      %{leads: :op} = field ->
        Enum.join([how(field, condition), condition["value"]], " ") |> capital()

      field ->
        [field.label, how(field, condition), value(field, condition["value"])]
        |> Enum.reject(&is_nil/1)
        |> Enum.join(" ")
    end
  end

  defp capital(<<first::utf8, rest::binary>>), do: String.upcase(<<first::utf8>>) <> rest

  defp how(field, condition),
    do: Enum.find_value(field[:ops] || [], fn {label, op} -> op == condition["op"] && label end)

  defp value(%{kind: :choice, choices: choices}, value),
    do: Enum.find_value(choices, fn {label, one} -> one == value && label end)

  defp value(%{kind: :money}, value) do
    with %Money{} = money <- Amount.held(value), do: Amount.words(money)
  end

  defp value(field, value) when is_integer(value),
    do: Enum.join([Localized.number(value) | List.wrap(field[:unit])], " ")

  defp value(_field, value) when is_binary(value), do: value
  defp value(_field, _nothing), do: nil
end
