# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.IoSource do
  @moduledoc """
  A plugin that brings rows from somewhere else than a file a person has, such as a warehouse system
  (`commerce:io:sources`). It is a choice of "From" on the form of each list it names:

      defmodule MyShop.Warehouse do
        use MishkaCommerce.Plugin.IoSource,
          key: "my_shop.warehouse",
          label: "Our warehouse",
          summary: "The stock as the warehouse counted it last."

        @impl true
        def lists, do: ["stock"]

        @impl true
        def fetch("stock", site_id), do: {:ok, "csv", [MyShop.Api.count(site_id)]}
      end

  `fetch/2` answers a file: the key of its format (`MishkaCommerce.Plugin.IoFormat`) and its text in pieces, which may be a stream.
  Commerce keeps it before it reads the first row, so it is asked once, a try and the real run read the same rows, and a run that was
  stopped goes on where it was. The columns are those an export of the list has.

  `{:error, sentence}` stops the run with that sentence. **Reach another server only through `MishkaCmsCore.Runtime.SafeFetch`**.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    callback :lists, [], [String.t()],
      doc: "The keys of the lists it brings rows for, such as `products`."

    callback :fetch,
             [list :: String.t(), site_id :: String.t()],
             {:ok, String.t(), Enumerable.t()} | {:error, String.t()},
             doc: "The format and the pieces of a file with the rows."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.io_sources()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
