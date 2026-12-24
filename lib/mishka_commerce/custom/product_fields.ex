# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.ProductFields do
  @moduledoc """
  What the "if" of a rule about a product can look at: all that the rule of a collection can
  (`MishkaCommerce.Catalogue.CollectionFields`), whether it is in a collection, and the plugins' parts
  (`MishkaCommerce.Plugin.RulePart`).
  """

  @behaviour MishkaCommerce.Conditions

  use Gettext, backend: MishkaCmsCore.Gettext

  import Ash.Expr

  alias MishkaCommerce.Catalogue.{CollectionFields, Collections, Product}
  alias MishkaCommerce.Conditions
  alias MishkaCommerce.Custom.RuleParts
  alias MishkaCommerce.Plugin.RulePart

  @impl true
  def all(site_id) do
    asked = CollectionFields.all(site_id)

    case Collections.names(site_id) do
      [] -> asked
      names -> asked ++ [collection(names)]
    end ++ RuleParts.conditions(:product, site_id)
  end

  defp collection(names) do
    %{
      key: "collection",
      label: gettext("Collection"),
      kind: :choice,
      choices: names,
      ops: [{gettext("is"), "in"}, {gettext("is not"), "not"}],
      icon: "folder"
    }
  end

  @impl true
  def holds(%{"field" => "collection", "op" => op, "value" => id}, site_id) when is_binary(id) do
    in_it = Collections.in_one(id, site_id)
    if op == "not", do: expr(not (^in_it)), else: in_it
  end

  def holds(%{"field" => key} = condition, site_id) do
    if RuleParts.ours?(key),
      do: Conditions.of_plugin(RulePart, Product, condition, site_id),
      else: CollectionFields.holds(condition, site_id)
  end
end
