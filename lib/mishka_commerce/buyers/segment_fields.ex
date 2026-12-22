# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.SegmentFields do
  @moduledoc """
  What a condition of a segment can look at, and the Ash expression each comes to: the built-in ones and the
  plugins' (`MishkaCommerce.Plugin.SegmentField`). No caller asks a plugin itself.

  A condition is `%{"field" => "tag", "op" => "has", "value" => "Studio"}`, as the form's rows make it
  (`MishkaCommerceWeb.FieldTypes.RuleRows`). One whose field is not here any more, or that fails, holds for nobody.

  What orders say of a buyer (how many, how much, the last one, the group) joins here with the orders.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  import Ash.Expr
  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.{Failure, Money, Plugins}
  alias MishkaCommerce.Plugin.SegmentField

  @built_in ["tag", "mail", "guest"]

  @doc "The fields a store's segments can look at, as the form's rows take them, with an `icon` for a list of them."
  @spec all(String.t() | nil) :: [map()]
  def all(site_id) do
    [
      %{
        key: "tag",
        label: gettext("Tag"),
        kind: :text,
        ops: [{gettext("has the tag"), "has"}, {gettext("does not have the tag"), "not"}],
        icon: "tag"
      },
      %{
        key: "mail",
        label: gettext("Agreed to email"),
        kind: :choice,
        ops: [{gettext("is"), "is"}],
        choices: yes_or_no(),
        icon: "mail"
      },
      %{
        key: "guest",
        label: gettext("Bought as a guest"),
        kind: :choice,
        ops: [{gettext("is"), "is"}],
        choices: yes_or_no(),
        icon: "user"
      }
      | plugins(site_id)
    ]
  end

  defp yes_or_no, do: [{gettext("yes"), "yes"}, {gettext("no"), "no"}]

  defp plugins(nil), do: []

  defp plugins(site_id) do
    for plugin <- Plugins.all(SegmentField, site_id),
        {:ok, %{kind: _} = asks} <- [Failure.guarded(plugin, :asks, [site_id])] do
      info = plugin.info()

      Map.merge(
        %{icon: "puzzle"},
        Map.merge(asks, %{key: info.key, label: info.label, plugin: true})
      )
    end
  end

  @doc "The expression over a customer that is true while the condition holds."
  @spec holds(map(), String.t()) :: term()
  def holds(%{"field" => "tag", "op" => op, "value" => tag}, _site_id)
      when op in ["has", "not"] and is_binary(tag) do
    case op do
      "has" -> expr(is_tagged(tag: ^tag))
      "not" -> expr(not is_tagged(tag: ^tag))
    end
  end

  def holds(%{"field" => "mail", "value" => "yes"}, _site_id), do: expr(takes_emails)
  def holds(%{"field" => "mail", "value" => "no"}, _site_id), do: expr(not takes_emails)
  def holds(%{"field" => "guest", "value" => "yes"}, _site_id), do: expr(not has_account)
  def holds(%{"field" => "guest", "value" => "no"}, _site_id), do: expr(has_account)

  def holds(%{"field" => key} = condition, site_id) when key not in @built_in do
    with {:ok, plugin} <- Plugins.fetch(SegmentField, key, site_id),
         {:ok, expression} <-
           Failure.guarded(plugin, :holds, [condition["op"], condition["value"], site_id]),
         %{valid?: true} <- Ash.Query.filter(Customer, ^expression) do
      expression
    else
      _off_failed_or_no_question -> expr(false)
    end
  end

  def holds(_unknown, _site_id), do: expr(false)

  @doc """
  The sentence of what is wrong with the conditions, or nil: each names a field the store has, a way to compare and a value
  of its kind.
  """
  @spec problem([map()], String.t()) :: String.t() | nil
  def problem(conditions, site_id) do
    fields = Map.new(all(site_id), &{&1.key, &1})

    Enum.find_value(conditions, fn condition ->
      if fits?(fields[condition["field"]], condition),
        do: nil,
        else: dgettext_noop("errors", "A condition needs another look.")
    end)
  end

  defp fits?(nil, _condition), do: false

  defp fits?(field, %{"value" => value} = condition),
    do: op?(field[:ops] || [], condition["op"]) and value?(field, value)

  defp fits?(%{kind: :none} = field, condition), do: op?(field[:ops] || [], condition["op"])
  defp fits?(_field, _condition), do: false

  defp op?([], _op), do: true
  defp op?(ops, op), do: Enum.any?(ops, fn {_label, one} -> one == op end)

  defp value?(%{kind: :none}, _value), do: true
  defp value?(%{kind: :text}, value), do: is_binary(value) and String.trim(value) != ""
  defp value?(%{kind: :choice, choices: all}, value), do: Enum.any?(all, &(elem(&1, 1) == value))
  defp value?(%{kind: :money}, value), do: is_integer(value) and value >= 0

  defp value?(%{kind: :number}, value) when is_integer(value), do: true
  defp value?(%{kind: :number}, value), do: is_binary(value) and value =~ ~r/\A\d+(\.\d{1,2})?\z/

  @doc "A condition in words: \"Tag has the tag Studio\"."
  @spec words(map(), [map()]) :: String.t()
  def words(%{"field" => key} = condition, fields) do
    case Enum.find(fields, &(&1.key == key)) do
      nil ->
        gettext("Something its plugin looked at, and the plugin is off")

      %{key: "tag"} = field ->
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

  defp value(%{kind: :money, currency: currency}, minor) when is_integer(minor) do
    {:ok, money} = Money.new(minor, currency)
    Money.format(money)
  end

  defp value(field, value) when is_integer(value),
    do: Enum.join([Localized.number(value) | List.wrap(field[:unit])], " ")

  defp value(_field, value) when is_binary(value), do: value
  defp value(_field, _nothing), do: nil
end
