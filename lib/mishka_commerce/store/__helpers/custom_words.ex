# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.CustomWords do
  @moduledoc """
  The sentences of `MishkaCommerce.Store.Helpers.ChangeWords` for what a store made itself: its custom fields, its types of
  record with their records, and its rules.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Custom.{Field, RecordType, Rule, TypeRecord}

  @doc "The resources that have their sentences here."
  @spec resources() :: [module()]
  def resources, do: [Field, RecordType, Rule, TypeRecord]

  @doc "The area of the shop `resource` is in."
  @spec area(module()) :: String.t()
  def area(Rule), do: gettext("Rules")
  def area(_field_or_type), do: gettext("Custom fields")

  @doc "What happened to the record called `name`, or `nil` for an action that has no sentence here."
  @spec text(module(), atom(), map(), String.t() | nil) :: String.t() | nil
  def text(Field, action, _data, name), do: field(action, name || gettext("a custom field"))
  def text(RecordType, action, _data, name), do: type(action, name || gettext("a record type"))
  def text(TypeRecord, action, _data, name), do: record(action, name || gettext("a record"))
  def text(Rule, action, data, name), do: rule(action, data, name || gettext("a rule"))

  defp field(action, name) when action in [:add, :master_add],
    do: gettext("The custom field {$name} was made", name: name)

  defp field(:update, name), do: gettext("The custom field {$name} was changed", name: name)
  defp field(:move_to, name), do: gettext("The custom field {$name} was moved", name: name)
  defp field(:archive, name), do: gettext("The custom field {$name} was deleted", name: name)
  defp field(:restore, name), do: gettext("The custom field {$name} was brought back", name: name)

  defp field(:erase, name),
    do: gettext("The custom field {$name} was deleted for good, with its values", name: name)

  defp field(_other, _name), do: nil

  defp type(action, name) when action in [:add, :master_add],
    do: gettext("The record type {$name} was made", name: name)

  defp type(:update, name), do: gettext("The record type {$name} was changed", name: name)
  defp type(:archive, name), do: gettext("The record type {$name} was deleted", name: name)
  defp type(:restore, name), do: gettext("The record type {$name} was brought back", name: name)
  defp type(_other, _name), do: nil

  defp record(:add, name), do: gettext("The record {$name} was made", name: name)
  defp record(:update, name), do: gettext("The record {$name} was changed", name: name)
  defp record(:archive, name), do: gettext("The record {$name} was deleted", name: name)
  defp record(:restore, name), do: gettext("The record {$name} was brought back", name: name)
  defp record(_other, _name), do: nil

  defp rule(action, _data, name) when action in [:add, :master_add],
    do: gettext("The rule {$name} was made", name: name)

  defp rule(:update, _data, name), do: gettext("The rule {$name} was changed", name: name)

  defp rule(:turn, %{"on" => true}, name),
    do: gettext("The rule {$name} was turned on", name: name)

  defp rule(:turn, %{"on" => false}, name),
    do: gettext("The rule {$name} was turned off", name: name)

  defp rule(:turn, _data, name), do: gettext("The rule {$name} was turned on or off", name: name)
  defp rule(:archive, _data, name), do: gettext("The rule {$name} was deleted", name: name)
  defp rule(:restore, _data, name), do: gettext("The rule {$name} was brought back", name: name)
  defp rule(_other, _data, _name), do: nil
end
