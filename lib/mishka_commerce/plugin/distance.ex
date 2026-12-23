# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Distance do
  @moduledoc """
  How far a buyer is from the shop, for a store whose own delivery goes by a distance. Commerce looks no address up on a
  map, so without a plugin of this kind such a delivery is offered to nobody, and the Shipping page says so.

      defmodule MyShop.ByMap do
        use MishkaCommerce.Plugin.Distance,
          key: "my_shop.by_map",
          label: "Distances by map",
          summary: "Looks an address up on a map."

        @impl true
        def distance(%{ship_from: from, postcode: postcode, country: country}, unit) do
          case MyShop.Map.between(from.address, {country, postcode}, unit) do
            {:ok, far} -> {:ok, far}
            :no_such_address -> :unknown
          end
        end
      end

  It is asked while a buyer waits, in a process of its own under the limit of the couriers. What it does not know is
  `:unknown`, and then the delivery is not offered: no address is taken for near. The first plugin that is on is asked.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.Delivery.Request
  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    callback :distance,
             [request :: Request.t(), unit :: :km | :miles],
             {:ok, number()} | :unknown,
             doc:
               "How far the address of the request is from its `ship_from`, in the unit asked for, or `:unknown`."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.shipping_distances()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
