# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Areas do
  @moduledoc """
  The areas of Commerce, and what each adds, folded in the order of `all/0`
  (`MishkaCommerce.Area`). The application, the routes, the sidebar, the settings, the topics and the
  seed read their lists from here, so a lane adds to its own area and to no shared file.
  """

  alias MishkaCommerce.Area

  @areas [
    MishkaCommerce.Store.Area,
    MishkaCommerce.Catalogue.Area,
    MishkaCommerce.Stock.Area,
    MishkaCommerce.Pay.Area,
    MishkaCommerce.Storefront.Area,
    MishkaCommerce.Carts.Area,
    MishkaCommerce.Delivery.Area,
    MishkaCommerce.Returns.Area,
    MishkaCommerce.Buyers.Area,
    MishkaCommerce.Offers.Area,
    MishkaCommerce.Orders.Area,
    MishkaCommerce.Numbers.Area,
    MishkaCommerce.Mail.Area,
    MishkaCommerce.Custom.Area,
    MishkaCommerce.Extend.Area,
    MishkaCommerce.Io.Area,
    MishkaCommerce.Automation.Area
  ]

  # Which areas define each callback, found once while this module compiles: every callback of an
  # area is optional.
  @having Map.new(Area.behaviour_info(:callbacks), fn {name, arity} ->
            {name,
             Enum.filter(@areas, fn area ->
               area |> Code.ensure_compiled!() |> function_exported?(name, arity)
             end)}
          end)

  @doc "Every area module, in the order their parts are folded."
  @spec all() :: [module()]
  def all, do: @areas

  @doc "The hooks and plugins every area ships."
  @spec plugins() :: [module()]
  def plugins, do: fold(:plugins)

  @doc "Every area's routes of `type`."
  @spec routes(MishkaCmsCore.ExtensionRouter.route_type()) :: [
          MishkaCmsCore.ExtensionRouter.route()
        ]
  def routes(type), do: fold(:routes, [type])

  @doc "Every area's sidebar entries, as maps."
  @spec menu() :: [map()]
  def menu, do: fold(:menu)

  @doc "Every area's settings."
  @spec settings() :: [MishkaCmsCore.Settings.definition()]
  def settings, do: fold(:settings)

  @doc "The topic areas the areas add to the ten of `MishkaCommerce.Topics`."
  @spec topics() :: [String.t()]
  def topics, do: fold(:topics)

  @doc "Every area's sample modules, in the order they must run."
  @spec samples() :: [module()]
  def samples, do: fold(:samples)

  @doc """
  The modules of Commerce that hear every happening (`MishkaCommerce.Extend.Happening`), or those of
  `config :mishka_commerce, listeners: [...]` instead, for a test.
  """
  @spec listeners() :: [module()]
  def listeners, do: Application.get_env(:mishka_commerce, :listeners) || fold(:listeners)

  @doc "The words the pages of every area say to a visitor, each once, or those of `config :mishka_commerce, words: [...]` instead, for a test."
  @spec words() :: [String.t()]
  def words, do: Application.get_env(:mishka_commerce, :words) || Enum.uniq(fold(:words))

  @doc """
  The modules that write the order of a payment: the areas', or those of `config :mishka_commerce, placing: [...]` instead, for
  a host or a test that keeps orders of its own.
  """
  @spec placing() :: [module()]
  def placing, do: Application.get_env(:mishka_commerce, :placing) || fold(:placing)

  defp fold(callback, args \\ []),
    do: @having |> Map.fetch!(callback) |> Enum.flat_map(&apply(&1, callback, args))
end
