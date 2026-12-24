# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.IoSourceCase do
  @moduledoc """
  What a source of rows keeps (`MishkaCommerce.Plugin.IoSource`), beside the contract of every plugin:

      defmodule MyShop.WarehouseTest do
        use MishkaCommerce.Test.IoSourceCase, plugin: MyShop.Warehouse, async: true
      end

  Each list it names is one rows are brought into, and it answers a file of a format the store has, which can be read, or a sentence.
  Another store is not offered it. A source that asks a server is given a stand-in for it in the test.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Io.{Formats, Lists, Sources}

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it names lists that rows are brought into", &names/1},
      {"it answers a file that can be read, or a sentence", &answers/1},
      {"it is offered to its store alone", &offers/1}
    ]
  end

  defp names(%{plugin: plugin}) do
    assert [_one | _more] = plugin.lists()
    for list <- plugin.lists(), do: assert(list |> Lists.fetch!() |> Lists.imports?())
  end

  defp answers(%{plugin: plugin, store: %{site: %{id: site_id}}}) do
    for list <- plugin.lists() do
      case plugin.fetch(list, site_id) do
        {:ok, format, pieces} -> read(format, pieces, site_id)
        {:error, sentence} -> assert String.valid?(sentence)
      end
    end
  end

  defp read(format, pieces, site_id) do
    assert {:ok, format} = Formats.fetch(format, site_id)
    assert Enum.all?(format.read(pieces), fn {line, cells} -> line > 0 and is_map(cells) end)
  end

  defp offers(%{plugin: plugin, store: %{site: site}, other: %{site: other}}) do
    for list <- plugin.lists() do
      assert {:ok, ^plugin} = Sources.fetch(plugin.info().key, list, site.id)
      assert Sources.fetch(plugin.info().key, list, other.id) == :error
    end
  end
end
