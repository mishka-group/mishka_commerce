# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.SegmentSamples do
  @moduledoc """
  The segments of a sample store (`MishkaCommerce.Dev.Samples`), of those whose conditions look at something Commerce
  knows by now. The others, by orders and by group, wait for the orders.
  """

  alias MishkaCommerce.Buyers.{Segment, SegmentFields}
  alias MishkaCommerce.Dev.{Sample, Samples}

  @doc "Makes the segments the store has not yet."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{site_id: site_id} = sample) do
    known = Enum.map(SegmentFields.all(site_id), & &1.key)
    ready? = fn row -> Enum.all?(row["conditions"], &(&1["field"] in known)) end
    Samples.fill(sample, "offers.segments", Segment, {"name", :name}, &make(&1, sample), ready?)
  end

  defp make(row, %{site_id: site_id, actor: actor}) do
    MishkaCommerce.create_segment!(
      %{
        name: row["name"],
        note: row["note"],
        conditions: Enum.map(row["conditions"], &condition/1)
      },
      tenant: site_id,
      actor: actor
    )
  end

  defp condition(%{"value" => true} = condition), do: %{condition | "value" => "yes"}
  defp condition(%{"value" => false} = condition), do: %{condition | "value" => "no"}
  defp condition(condition), do: condition
end
