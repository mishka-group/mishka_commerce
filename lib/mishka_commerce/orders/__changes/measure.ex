# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.Measure do
  @moduledoc """
  Counts how long a step really takes: over the orders that reached it in the last 30 days, how long each waited for it and how
  long after it was placed. A test order is none of them, and an order that went back and came again counts each time it came.
  """

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Orders.OrderEvent

  @days 30

  @impl true
  def change(changeset, _opts, _context),
    do: Changeset.before_action(changeset, &counted/1)

  defp counted(%{data: %{key: key, site_id: site_id}} = changeset) do
    since = DateTime.add(DateTime.utc_now(), -@days, :day)

    sums =
      OrderEvent
      |> Ash.Query.filter(kind == :step and step_key == ^key and at >= ^since and not test)
      |> Ash.aggregate!(
        [
          {:count, :count},
          {:took, :avg, field: :waited_seconds},
          {:age, :avg, field: :age_seconds}
        ],
        tenant: site_id,
        authorize?: false
      )

    Changeset.force_change_attributes(changeset, %{
      took_count: sums.count,
      took_seconds: whole(sums.took),
      age_seconds: whole(sums.age),
      measured_at: DateTime.utc_now()
    })
  end

  defp whole(nil), do: nil
  defp whole(%Decimal{} = number), do: number |> Decimal.round() |> Decimal.to_integer()
  defp whole(number), do: round(number)
end
