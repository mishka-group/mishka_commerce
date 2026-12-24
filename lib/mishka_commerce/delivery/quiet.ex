# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Quiet do
  @moduledoc """
  How long a parcel may be on the road with nothing heard of it before it counts as slow, and when its courier is asked again.

  A courier that is followed scans a parcel almost every day (`commerce.delivery.quiet_days`). Of one whose number a person typed nobody hears a word, so it has the time a
  parcel usually takes (`commerce.delivery.unseen_days`).
  """

  alias MishkaCommerce.Delivery.Couriers
  alias MishkaCommerce.Settings

  @look_hours 3

  @doc "From when on the parcel is slow, when it was last heard of at `at`."
  @spec from(DateTime.t(), struct()) :: DateTime.t()
  def from(at, %{site_id: site_id} = parcel) do
    key = if Couriers.follows?(parcel), do: "quiet_days", else: "unseen_days"
    DateTime.add(at, Settings.get("commerce.delivery." <> key, site_id), :day)
  end

  @doc "When the courier of the parcel is asked for news again, nil for one nobody can ask."
  @spec look_at(DateTime.t(), struct()) :: DateTime.t() | nil
  def look_at(at, parcel),
    do: if(Couriers.follows?(parcel), do: DateTime.add(at, @look_hours, :hour))
end
