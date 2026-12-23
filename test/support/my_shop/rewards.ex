# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Rewards do
  @moduledoc "Gives a buyer points once an order is paid, as many as the store said."

  use MishkaCommerce.Plugin.Notice,
    on: MishkaCommerce.Events.order_paid(),
    key: "my_shop.rewards",
    label: "Rewards",
    summary: "Gives a buyer points for each order.",
    maker: "My Shop",
    mark: %{icon: "gift", colour: "#fdf3dc", ink: "#8a5a00"},
    settings: MyShop.Rewards.Settings

  alias MishkaCommerce.Plugins

  defmodule Settings do
    @moduledoc "What a store fills in."
    use GuardedStruct

    guardedstruct do
      field :rate, integer(),
        default: 5,
        derives: "validate(integer, min_len=1, max_len=50)",
        hint: "Points for each order"

      field :api_token, String.t(), derives: "validate(string, max_len=100)"
    end

    @doc "What is kept sealed."
    @spec secrets() :: [atom()]
    def secrets, do: [:api_token]
  end

  @impl true
  def heard(_payload, site_id) do
    %Settings{rate: _rate} = Plugins.settings(__MODULE__, site_id)
    :ok
  end
end
