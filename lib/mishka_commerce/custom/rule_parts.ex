# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.RuleParts do
  @moduledoc """
  What a rule is made of in a store (`MishkaCommerce.Custom.Rule`): the conditions and the steps that fit its event, Commerce's own
  and the plugins' (`MishkaCommerce.Plugin.RulePart`), as the rows of a form take them (`MishkaCommerceWeb.FieldTypes.RuleRows`).
  No caller asks a plugin itself.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.{Conditions, Failure, Permissions, Plugins}
  alias MishkaCommerce.Custom.{Moments, OrderFields, ProductFields, Steps}
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Plugin.RulePart

  @about %{order: {Order, OrderFields}, product: {Product, ProductFields}}

  @doc "What the \"if\" of a rule on `event` can ask in the store."
  @spec asked(String.t(), String.t() | nil) :: [map()]
  def asked(event, site_id) do
    {_resource, fields} = @about[Moments.subject(event)]
    fields.all(site_id)
  end

  @doc "What the \"then\" of a rule on `event` can do in the store."
  @spec done(String.t(), String.t() | nil) :: [map()]
  def done(event, site_id), do: event |> Moments.subject() |> Steps.all(site_id)

  @doc """
  The records the event is about for which all the conditions hold, as a query of the store. With no condition it is every one.
  """
  @spec fits(String.t(), [map()], String.t()) :: Ash.Query.t()
  def fits(event, conditions, site_id) do
    {resource, fields} = @about[Moments.subject(event)]
    query = resource |> Ash.Query.for_read(:read, %{}, tenant: site_id, authorize?: false)

    case conditions do
      [] -> query
      some -> Ash.Query.filter(query, ^Conditions.joined(some, fields, site_id))
    end
  end

  @doc "The conditions of the plugins about a `subject`."
  @spec conditions(Moments.subject(), String.t() | nil) :: [map()]
  def conditions(subject, site_id), do: parts(:condition, subject, site_id)

  @doc "The steps of the plugins about a `subject`."
  @spec steps(Moments.subject(), String.t() | nil) :: [map()]
  def steps(subject, site_id), do: parts(:step, subject, site_id)

  defp parts(_part, _subject, nil), do: []

  defp parts(part, subject, site_id) do
    for plugin <- Plugins.all(RulePart, site_id),
        %{part: ^part, about: ^subject} = info <- [plugin.info()],
        {:ok, %{kind: _kind} = asks} <- [Failure.guarded(plugin, :asks, [site_id])] do
      Map.merge(asks, %{
        key: info.key,
        label: info.label,
        icon: info.icon,
        needs: info.needs || needs(part, subject),
        plugin: true
      })
    end
  end

  defp needs(:step, :order), do: :order_move
  defp needs(_part, _subject), do: nil

  @doc """
  The permission a person lacks for a rule on `event` with these parts, in words, or nil. A rule works as the system, so who makes one
  must be allowed what it looks at and what it does.
  """
  @spec lacks(String.t(), [map()], [map()], String.t(), struct() | nil) :: String.t() | nil
  def lacks(event, conditions, steps, site_id, actor) do
    parts = needed(conditions, asked(event, site_id)) ++ needed(steps, done(event, site_id))

    [about(Moments.subject(event)) | parts]
    |> Enum.reject(&(&1 == nil))
    |> Enum.uniq()
    |> Enum.find(&(not AccessPermissions.match?(actor, %{}, permissions: Permissions.names(&1))))
    |> area()
  end

  defp about(:order), do: :order
  defp about(:product), do: :catalogue

  defp needed(given, fields), do: Enum.map(given, &(Conditions.field(fields, &1) || %{})[:needs])

  defp area(nil), do: nil
  defp area(:order), do: gettext("the orders")
  defp area(:order_move), do: gettext("moving orders")
  defp area(:order_cancel), do: gettext("cancelling orders")
  defp area(:refund), do: gettext("giving money back")
  defp area(:customer), do: gettext("the customers")
  defp area(:catalogue), do: gettext("the products")
  defp area(:stock), do: gettext("the stock")

  @doc "Whether a plugin of rules has the key, on or off."
  @spec ours?(String.t()) :: boolean()
  def ours?(key),
    do: Enum.any?(Plugins.installed(RulePart), &(&1.__contract_values__().key == key))

  @doc "A step in words: \"Add a tag to the buyer: Studio\"."
  @spec step_words(map(), [map()]) :: String.t()
  def step_words(step, steps) do
    case Conditions.field(steps, step) do
      nil -> gettext("Something its plugin did, and the plugin is off")
      %{kind: :none, label: label} -> label
      %{label: label} = asks -> with_value(label, Conditions.words(step, [%{asks | label: nil}]))
    end
  end

  defp with_value(label, ""), do: label
  defp with_value(label, value), do: gettext("{$step}: {$value}", step: label, value: value)
end
