# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Tracking do
  @moduledoc """
  The one door for what a courier says of a parcel. A plugin whose courier calls it by a webhook hands the scans on, once it proved that the call is the courier's:

      Tracking.heard(site_id, "my_shop.fast_post", "FP123", [
        %{key: "9f2", kind: :picked_up, at: ~U[2026-07-31 14:20:00Z], place: "Portland, OR"}
      ])
      #=> {:ok, 1}

  A courier that calls nobody is asked instead (`c:MishkaCommerce.Plugin.Carrier.scans/1`), by a job.

  Each scan is read by `MishkaCommerce.Plugin.Carrier.Scan` and written once, by its `key`. One that comes twice, late or in another order changes nothing twice
  (`MishkaCommerce.Delivery.Changes.Heard`). A scan that is no scan is left out and counted, and the others stay.

  A number of no parcel of the store answers `{:error, :unknown}`: a courier may speak of a parcel that was sent without Commerce.

  ## Telemetry

    * `[:mishka_cms, :commerce_delivery, :parcel]`: a parcel moved, `%{count: 1}` with `%{site_id:, from:, to:, test:}`;
    * `[:mishka_cms, :commerce_delivery, :scans]`: what a courier said, `%{count:, wrong:}` with `%{site_id:, carrier:}`. Never a number, a name or a place.
  """

  require Ash.Query

  alias MishkaCommerce.Delivery.Shipment
  alias MishkaCommerce.Plugin.Carrier.Scan

  @event [:mishka_cms, :commerce_delivery, :scans]

  @doc "What the courier `carrier`, by the key of its plugin, says of its parcel `number`. Answers how many scans were read."
  @spec heard(String.t(), String.t(), String.t(), [map()], keyword()) ::
          {:ok, non_neg_integer()} | {:error, :unknown | term()}
  def heard(site_id, carrier, number, scans, opts \\ [])
      when is_binary(site_id) and is_binary(carrier) and is_binary(number) and is_list(scans) do
    number = String.replace(number, ~r/\s+/, "")

    Shipment
    |> Ash.Query.filter(carrier == ^carrier and tracking_number == ^number and state != :opened)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      nil -> {:error, :unknown}
      parcel -> write(parcel, scans, opts)
    end
  end

  @doc "Writes what the courier of `parcel` said. `expected_at:` is when it means to be there."
  @spec write(struct(), [map()], keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def write(%{site_id: site_id, carrier: carrier} = parcel, scans, opts \\ []) do
    {read, wrong} = Enum.split_with(Enum.map(scans, &Scan.read/1), &match?({:ok, _scan}, &1))

    :telemetry.execute(@event, %{count: length(read), wrong: length(wrong)}, %{
      site_id: site_id,
      carrier: carrier
    })

    input = %{scans: Enum.map(read, &elem(&1, 1)), expected_at: opts[:expected_at]}

    case Ash.update(parcel, input, action: :system_hear, tenant: site_id, authorize?: false) do
      {:ok, _parcel} -> {:ok, length(read)}
      {:error, error} -> {:error, error}
    end
  end
end
