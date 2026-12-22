# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.SegmentField do
  @moduledoc """
  Something a segment can look at, of a plugin's own, beside a customer's tags and what they said yes to: loyalty
  points, a birthday, a membership.

      defmodule MyShop.Points do
        use MishkaCommerce.Plugin.SegmentField,
          key: "my_shop.points",
          label: "Loyalty points",
          summary: "How many points a buyer has."

        import Ash.Expr

        @impl true
        def asks(_site_id),
          do: %{kind: :number, min: 0, ops: [{gettext("is over"), "over"}]}

        @impl true
        def holds("over", points, _site_id),
          do: expr(exists(MyShop.Card, customer_id == parent(id) and points > ^points))
      end

  `use MishkaCommerce.Test.SegmentFieldCase, plugin: MyShop.Points, op: "over", value: 100` proves one.

  `holds/3` answers an **Ash expression over `MishkaCommerce.Buyers.Customer`**, never a text of SQL: it is joined
  with the segment's other conditions into one query. A value a person typed goes in with `^`. It reads nothing itself.

  One that raises, or whose plugin is switched off, holds for nobody, so a discount for its segment is
  never open to everybody by mistake.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  guardedstruct using: {__MODULE__, :joins} do
    callback :asks, [site_id :: String.t()], map(),
      doc:
        "What a seller fills in: `kind` (`:number`, `:money`, `:text`, `:choice`, `:none`) with its `ops`, `choices`, `unit`, `min` and `max`, as `MishkaCommerceWeb.FieldTypes.RuleRows` takes them."

    callback :holds, [op :: String.t() | nil, value :: term(), site_id :: String.t()], term(),
      doc: "The Ash expression over a customer that is true for who fits."
  end

  @doc "The event the fields join."
  @spec event() :: String.t()
  def event, do: MishkaCommerce.Events.segments_fields()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: MishkaCommerce.Plugin.joins(event(), opts)
end
