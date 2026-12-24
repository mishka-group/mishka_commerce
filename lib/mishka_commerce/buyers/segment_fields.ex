# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.SegmentFields do
  @moduledoc """
  What a condition of a segment can look at, and the Ash expression each comes to: the built-in ones and the
  plugins' (`MishkaCommerce.Plugin.SegmentField`). No caller asks a plugin itself.

  A condition is `%{"field" => "tag", "op" => "has", "value" => "Studio"}`, as the form's rows make it
  (`MishkaCommerce.Conditions`). One whose field is not here any more, or that fails, holds for nobody.

  What orders say of a buyer (how many, how much, the last one, the group) joins here with the orders.
  """

  @behaviour MishkaCommerce.Conditions

  use Gettext, backend: MishkaCmsCore.Gettext

  import Ash.Expr

  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Conditions
  alias MishkaCommerce.Custom.FieldConditions
  alias MishkaCommerce.Plugin.SegmentField

  @built_in ["tag", "mail", "guest"]

  @impl true
  def all(site_id) do
    [
      %{
        key: "tag",
        label: gettext("Tag"),
        kind: :text,
        ops: [{gettext("has the tag"), "has"}, {gettext("does not have the tag"), "not"}],
        icon: "tag",
        leads: :op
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
      | FieldConditions.all([:customer], site_id) ++ Conditions.plugins(SegmentField, site_id)
    ]
  end

  defp yes_or_no, do: [{gettext("yes"), "yes"}, {gettext("no"), "no"}]

  @impl true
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

  def holds(%{"field" => "custom." <> _name} = condition, site_id),
    do: FieldConditions.holds(condition, [:customer], site_id)

  def holds(%{"field" => key} = condition, site_id) when key not in @built_in,
    do: Conditions.of_plugin(SegmentField, Customer, condition, site_id)

  def holds(_unknown, _site_id), do: expr(false)

  @doc "A condition in words: \"Has the tag Studio\"."
  @spec words(map(), [map()]) :: String.t()
  defdelegate words(condition, fields), to: Conditions
end
