# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Area do
  @moduledoc """
  What an area of Commerce (its products, its orders, its emails) adds to the extension. Each area
  has one module, `MishkaCommerce.<Area>.Area`, and `MishkaCommerce.Areas` folds them, so a new
  plugin, page, menu entry or setting never touches a file two areas share.

  Every callback is optional: an area writes only the ones it has something for.

      defmodule MishkaCommerce.Stock.Area do
        @behaviour MishkaCommerce.Area

        @impl true
        def plugins, do: [MishkaCommerce.Stock.Hooks.Parts]

        @impl true
        def routes(:admin), do: [{:live, "/commerce/stock", MishkaCommerceWeb.Live.Admin.Dashboard.Stock.Index, :index}]
        def routes(_type), do: []
      end

  `menu/0`, `routes/1` and `plugins/0` are read while the extension compiles, so an area module names
  a page or a hook but never calls one.
  """

  alias MishkaCmsCore.{ExtensionRouter, Settings}

  @doc "The mishka_installer hooks and the plugins the area ships, supervised by the extension."
  @callback plugins() :: [module()]

  @doc "The area's routes, as `c:MishkaCmsCore.ExtensionRouter.routes/1` takes them."
  @callback routes(ExtensionRouter.route_type()) :: [ExtensionRouter.route()]

  @doc "The area's sidebar entries, maps for `MishkaCmsCore.Sidebar.items!/1`, its labels marked with `gettext_noop/1`."
  @callback menu() :: [map()]

  @doc "The area's plain switches and numbers, each made with `MishkaCommerce.Settings.define/3`."
  @callback settings() :: [Settings.definition()]

  @doc "Topic areas beyond the ten of `MishkaCommerce.Topics`."
  @callback topics() :: [String.t()]

  @doc "Fill the sample stores: modules with a `run/1`, given the store (`MishkaCommerce.Dev.Samples`)."
  @callback samples() :: [module()]

  @doc "Modules of Commerce that must hear what happened for sure (`MishkaCommerce.Extend.Happening`)."
  @callback listeners() :: [module()]

  @doc "The module that writes the order of a payment (`MishkaCommerce.Pay.Placing`)."
  @callback placing() :: [module()]

  @doc """
  The words the area's pages say to a visitor: the keys of `MishkaCmsCore.Runtime.Translations`, in English. The page Languages
  and currencies counts how many are written.
  """
  @callback words() :: [String.t()]

  @optional_callbacks plugins: 0,
                      routes: 1,
                      menu: 0,
                      settings: 0,
                      topics: 0,
                      samples: 0,
                      listeners: 0,
                      placing: 0,
                      words: 0
end
