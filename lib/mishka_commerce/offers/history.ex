# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.History do
  @moduledoc """
  What was done to one discount and by whom, from the log of what happened (`MishkaCommerce.EventLog`). A code is in no row of
  it. The one who asks read the discount before, under its own policy.
  """

  require Ash.Query

  alias MishkaCommerce.EventLog
  alias MishkaCommerce.Offers.Discount

  @doc "The last things that were done, the newest first: what, when and the name of who did it."
  @spec of(struct(), pos_integer()) :: [
          %{action: atom(), at: DateTime.t(), who: String.t() | nil}
        ]
  def of(%Discount{id: id, site_id: site_id}, most \\ 12) do
    EventLog
    |> Ash.Query.filter(record_id == ^id and resource == ^Discount and site_id == ^site_id)
    |> Ash.Query.sort(occurred_at: :desc, id: :desc)
    |> Ash.Query.limit(most)
    |> Ash.Query.load(:actor)
    |> Ash.read!(authorize?: false)
    |> Enum.map(&%{action: &1.action, at: &1.occurred_at, who: &1.actor && &1.actor.name})
  end
end
