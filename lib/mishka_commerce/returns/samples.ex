# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Samples do
  @moduledoc """
  What the buyers of a sample store (`MishkaCommerce.Dev.Samples`) send back. Each is asked for as a buyer asks. Those of the design that
  are further on are then written as they would be by now, as nobody was there to say yes and no money moved.
  """

  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Returns
  alias MishkaCommerce.Returns.Return

  @reasons %{"mind" => "changed_mind"}
  @wants %{"replacement" => :another, "money" => :money}

  @doc "Asks for the returns the store has not yet."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{site_id: site_id} = sample) do
    of = fn row -> Pay.Samples.order_id(site_id, row["order"]) end
    asked = Ash.read!(Return, tenant: site_id, authorize?: false, page: false)
    held = MapSet.new(asked, & &1.order_id)
    {kept, missing} = sample |> Samples.rows("returns") |> Enum.split_with(&(of.(&1) in held))

    for row <- missing, do: made(row, of.(row), sample)
    %{made: length(missing), kept: length(kept)}
  end

  defp made(row, order_id, %{site_id: site_id} = sample) do
    order =
      MishkaCommerce.get_order!(order_id, tenant: site_id, authorize?: false, load: [:lines])

    line = order.lines |> Enum.sort_by(& &1.position) |> Enum.at(row["line"])

    {:ok, return} =
      Returns.ask(order, %{
        reason: Map.get(@reasons, row["kind"], row["kind"]),
        wants: Map.fetch!(@wants, row["wants"]),
        words: row["note"],
        pieces: [%{line_id: line.id, quantity: row["quantity"]}]
      })

    at = Samples.ago(sample, row["asked_minutes_ago"], :minute)
    now = Map.put(stands(row["state"], return, at), :asked_at, at)
    Ash.Seed.update!(return, now, tenant: site_id)
  end

  defp stands("requested", _return, _at), do: %{}

  defp stands("approved", _return, at),
    do: %{state: :approved, approved_at: DateTime.add(at, 2, :hour)}

  defp stands("refunded", return, at) do
    %{
      state: :settled,
      approved_at: DateTime.add(at, 1, :hour),
      received_at: DateTime.add(at, 20, :hour),
      settled_at: DateTime.add(at, 21, :hour),
      restocked: not return.faulty,
      given: return.items
    }
  end
end
