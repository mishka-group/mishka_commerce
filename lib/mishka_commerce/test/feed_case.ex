# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.FeedCase do
  @moduledoc """
  What a feed keeps (`MishkaCommerce.Plugin.Feed`), beside the contract of every plugin:

      defmodule MyShop.PriceListTest do
        use MishkaCommerce.Test.FeedCase, plugin: MyShop.PriceList, async: true
      end

  It is asked for a whole product, one with nothing but a name, and one whose name is full of signs: each is written as text
  or left out with a reason, and never fails. Then a store with a product builds the feed and reads its file.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  import MishkaCommerce.Test.Storefront, only: [things: 0]

  alias MishkaCommerce.Storefront.Feeds

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it writes a product or says why not", &writes/1},
      {"it writes what comes first and last as text", &frames/1},
      {"a store builds it, and it is off for another", &builds/1}
    ]
  end

  defp writes(%{plugin: plugin}) do
    for thing <- things() do
      case plugin.entry(thing) do
        {:ok, entry} -> assert entry |> IO.iodata_to_binary() |> String.valid?()
        {:skip, reason} -> assert is_atom(reason)
      end
    end
  end

  defp frames(%{plugin: plugin}) do
    store = %{
      name: "Oak & <Ash>",
      url: "https://shop.example/en/shop",
      base: "https://shop.example",
      language: "en",
      currency: "USD"
    }

    for edge <- [:open, :close], function_exported?(plugin, edge, 1) do
      assert plugin |> apply(edge, [store]) |> IO.iodata_to_binary() |> String.valid?()
    end
  end

  defp builds(%{plugin: plugin, store: %{site: site}, other: %{site: other}}) do
    key = plugin.info().key

    for {^plugin, feed} <- Feeds.all(site.id) do
      assert {:ok, %{version: _version}} = Feeds.build(feed)
    end

    assert plugin in Enum.map(Feeds.all(site.id), &elem(&1, 0))
    refute plugin in Enum.map(Feeds.all(other.id), &elem(&1, 0))
    assert :error = Feeds.file(other.id, key)
  end
end
