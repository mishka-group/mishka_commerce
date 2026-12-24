# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Moments do
  @moduledoc """
  When a rule can run (`MishkaCommerce.Custom.Rule`): the events a webhook can send as well, by the same names and words
  (`MishkaCommerce.Extend.Outward`), each with the record its conditions look at.

  | Event | Looks at | How often a rule runs on it |
  |---|---|---|
  | `order.placed`, `order.paid`, `order.shipped`, `order.delivered`, `order.cancelled` | the order | once an order, though a step is taken back and done again |
  | `order.step_changed` | the order | once for each step |
  | `shipment.slow` | the order of the parcel | each time nothing was heard of one for too long |
  | `refund.created` | the order | each time |
  | `product.created` | the product | once |
  | `product.updated` | the product | each time |
  | `stock.low` | the product of the variant | each time it runs low |

  `stock.changed` is not one of them: every sale would be a run. An event that Commerce does not tell yet is not offered.
  """

  import Ash.Expr
  require Ash.Query

  alias MishkaCommerce.Extend.{Happening, Outward}

  @type subject :: :order | :product
  @type heard :: %{
          event: String.t(),
          subject: subject(),
          record_id: String.t(),
          variant_id: String.t() | nil,
          called: String.t() | nil,
          heard: String.t()
        }

  @moments [
    {"order.placed", :order},
    {"order.paid", :order},
    {"order.step_changed", :order},
    {"order.shipped", :order},
    {"order.delivered", :order},
    {"order.cancelled", :order},
    {"shipment.slow", :order},
    {"refund.created", :order},
    {"product.created", :product},
    {"product.updated", :product},
    {"stock.low", :product}
  ]

  @names Enum.map(@moments, &elem(&1, 0))
  @subjects Map.new(@moments)
  @each_time ["shipment.slow", "refund.created", "product.updated", "stock.low"]

  @doc "The events a rule can wait for, in the order a form has them."
  @spec all() :: [String.t()]
  def all, do: @names

  @doc "The event in the reader's words: \"The money arrived\"."
  @spec label(String.t()) :: String.t()
  defdelegate label(event), to: Outward

  @doc "What the event is about."
  @spec subject(String.t()) :: subject()
  def subject(event), do: Map.get(@subjects, event, :order)

  @doc "What a rule hears of what happened: the record to look at, and in `heard` the key that makes it one run."
  @spec of(Happening.t()) :: heard()
  def of(%Happening{event: event, called: called} = happening) do
    record = record(happening)

    Map.merge(record, %{
      event: event,
      subject: subject(event),
      called: called,
      heard: event <> ":" <> key(happening, record)
    })
  end

  defp record(%{event: "stock.low", record_id: id, facts: %{"product_id" => product_id}}),
    do: %{record_id: product_id, variant_id: id}

  defp record(%{record_id: id}), do: %{record_id: id, variant_id: nil}

  defp key(%{event: "order.step_changed", facts: %{"step" => step}}, %{record_id: id}),
    do: id <> ":" <> step

  defp key(%{event: event, id: happening_id}, _record) when event in @each_time, do: happening_id
  defp key(_once, %{record_id: id}), do: id

  @doc """
  The records of `query` the event happened to, for a rule that is tried out. A change of a product leaves no mark, so
  `product.updated` is every product.
  """
  @spec happened_to(Ash.Query.t(), String.t()) :: Ash.Query.t()
  def happened_to(query, event), do: Ash.Query.filter(query, ^mark(event))

  defp mark("order.paid"), do: expr(not is_nil(paid_at))
  defp mark("order.step_changed"), do: expr(exists(events, kind == :step))
  defp mark("order.shipped"), do: expr(exists(events, kind == :step and step_key == "shipped"))

  defp mark("order.delivered"),
    do: expr(exists(events, kind == :step and step_key == "delivered"))

  defp mark("shipment.slow"), do: expr(exists(parcels, not is_nil(quiet_at)))
  defp mark("order.cancelled"), do: expr(state == :ended)
  defp mark("refund.created"), do: expr(payment_state in [:partly_refunded, :refunded])
  defp mark("stock.low"), do: expr(exists(shelf, state in [:low, :sold_out]))
  defp mark(_every_one), do: expr(true)
end
