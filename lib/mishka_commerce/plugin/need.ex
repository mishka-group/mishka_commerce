# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Need do
  @moduledoc """
  Something that waits for a person (`commerce:overview:needs`): a line under "Needs you" on the Overview, and the same line in
  the bell of the top bar.

      defmodule MyShop.LateCouriers do
        use MishkaCommerce.Plugin.Need,
          key: "my_shop.late_couriers",
          label: "Late couriers",
          summary: "Says when a courier did not come.",
          permissions: ["admin:dashboard:commerce:delivery"]

        @impl true
        def lines(user) do
          count = MyShop.Couriers.late(user)

          [
            %{
              id: "late",
              title: "A courier did not come",
              count: count,
              icon: "truck",
              tone: :warn,
              link: "/admin/dashboard/my_shop/couriers"
            }
          ]
        end
      end

  `lines/1` answers the fields of `MishkaCommerce.Numbers.Need`, for the store of `user`, or for every one when they have no
  `site_id`. A line with a `count` of 0 is not shown, so a plugin may answer all of its lines always. It is asked each time an
  admin page opens: make it one grouped read.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    field :permissions, list(),
      default: [],
      derives: "validate(list)",
      doc: "Who it is asked for: holding any of them is enough, and everybody when it names none."

    callback :lines, [user :: map()], [map()],
      doc: "What waits, as `MishkaCommerce.Numbers.Need` takes it."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.overview_needs()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
