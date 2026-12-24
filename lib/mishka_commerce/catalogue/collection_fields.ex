# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.CollectionFields do
  @moduledoc """
  What the rule of a collection can look at, and the Ash expression over a product each comes to: the built-in ones and the
  plugins' (`MishkaCommerce.Plugin.CollectionRule`). No caller asks a plugin itself.

  A rule is `%{"field" => "price", "op" => "under", "value" => %{"amount" => "40.00", "currency" => "USD"}}` (`MishkaCommerce.Conditions`).

  | Field | Fits a product |
  |---|---|
  | `price` | whose lowest price of a variant on sale is `under` or `over` the amount |
  | `option` | one of whose variants on sale has the value, whatever the case of its letters |
  | `text` | with the word in its name or tagline, in any language |
  | `type` | of that type |
  | `custom.glaze` | what a custom field of it, or of a variant of it, asks (`MishkaCommerce.Custom.FieldConditions`) |
  | `stock` | that is not sold out, or is sold ahead: what a store that hides the sold out shows (`MishkaCommerce.Stock.Preparations.OnTheSite`) |

  The price and the stock ask what the product keeps of its variants (`MishkaCommerce.Catalogue.OnSale`), so the database can do
  it for a hundred thousand products at once.
  """

  @behaviour MishkaCommerce.Conditions

  use Gettext, backend: MishkaCmsCore.Gettext

  import Ash.Expr

  alias MishkaCommerce.{Amount, Conditions, Plugins}
  alias MishkaCommerce.Catalogue.Helpers.Stores
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Custom.FieldConditions
  alias MishkaCommerce.Plugin.CollectionRule
  alias MishkaCommerce.Stock.Preparations.OnTheSite

  @built_in ["price", "option", "text", "type", "stock"]
  @records [:product, :variant]

  @impl true
  def all(site_id) do
    [
      %{
        key: "price",
        label: gettext("Price"),
        kind: :money,
        min: least(site_id),
        currency: currency(site_id),
        ops: [{gettext("is under"), "under"}, {gettext("is over"), "over"}],
        icon: "coin",
        note: gettext("Under or over an amount. The lowest price of the variants counts.")
      },
      %{
        key: "option",
        label: gettext("Option of a variant"),
        kind: :text,
        ops: [{gettext("is"), "is"}],
        icon: "layers",
        note: gettext("In when one of its variants has the value, such as a colour or a size.")
      },
      %{
        key: "text",
        label: gettext("Name or tagline"),
        kind: :text,
        ops: [{gettext("contains"), "has"}],
        icon: "edit",
        note: gettext("Contains a word, in any language of the store.")
      },
      %{
        key: "type",
        label: gettext("Type"),
        kind: :text,
        ops: [{gettext("is"), "is"}],
        icon: "tag",
        note: gettext("The type given to the product in its editor.")
      },
      %{
        key: "stock",
        label: gettext("Stock"),
        kind: :none,
        ops: [{gettext("is not sold out"), "left"}],
        icon: "box",
        note: gettext("Only products that can be ordered now, one that is sold ahead too.")
      }
      | FieldConditions.all(@records, site_id) ++ plugins(site_id)
    ]
  end

  defp least(site_id), do: site_id |> currency() |> Amount.least()

  defp currency(nil), do: "USD"
  defp currency(site_id), do: Stores.currencies([site_id])[site_id]

  defp plugins(site_id) do
    notes = Map.new(infos(site_id), &{&1.key, &1.summary})

    for field <- Conditions.plugins(CollectionRule, site_id),
        do: Map.put_new(field, :note, notes[field.key])
  end

  defp infos(nil), do: []
  defp infos(site_id), do: Plugins.infos(CollectionRule, site_id)

  @impl true
  def holds(%{"field" => "price", "op" => op, "value" => value}, _site_id)
      when op in ["under", "over"] do
    case {Amount.held(value), op} do
      {nil, _op} -> expr(false)
      {%{amount: amount}, "under"} -> expr(price_from[:amount] < ^amount)
      {%{amount: amount}, "over"} -> expr(price_from[:amount] > ^amount)
    end
  end

  def holds(%{"field" => "option", "value" => value}, _site_id) when is_binary(value) do
    expr(
      exists(
        variants,
        active and
          fragment(
            "EXISTS (SELECT 1 FROM jsonb_each_text(?) AS o(k, v) WHERE lower(o.v) = lower(?))",
            option_values,
            ^value
          )
      )
    )
  end

  def holds(%{"field" => "text", "value" => word}, _site_id) when is_binary(word) do
    expr(
      exists(
        texts,
        contains(string_downcase(name), string_downcase(^word)) or
          contains(string_downcase(tagline), string_downcase(^word))
      )
    )
  end

  def holds(%{"field" => "type", "value" => type}, _site_id) when is_binary(type),
    do: expr(string_downcase(type) == string_downcase(^type))

  def holds(%{"field" => "stock"}, _site_id), do: OnTheSite.left()

  def holds(%{"field" => "custom." <> _name} = rule, site_id),
    do: FieldConditions.holds(rule, @records, site_id)

  def holds(%{"field" => key} = rule, site_id) when key not in @built_in,
    do: Conditions.of_plugin(CollectionRule, Product, rule, site_id)

  def holds(_unknown, _site_id), do: expr(false)

  @doc """
  Whose field `rule` looks at, for the pages to say when nothing fits because a plugin is off: `{:on, label}`, `{:off, label}` while the store has it off, `{:off, nil}` when it is
  not installed any more, or nil for a field of our own.
  """
  @spec plugin(map(), String.t()) :: {:on | :off, String.t() | nil} | nil
  def plugin(%{"field" => key}, _site_id) when key in @built_in, do: nil
  def plugin(%{"field" => "custom." <> _name}, _site_id), do: nil

  def plugin(%{"field" => key}, site_id) do
    case Enum.find(Plugins.installed(CollectionRule), &(&1.__contract_values__().key == key)) do
      nil -> {:off, nil}
      plugin -> {if(Plugins.on?(plugin, site_id), do: :on, else: :off), plugin.info().label}
    end
  end
end
