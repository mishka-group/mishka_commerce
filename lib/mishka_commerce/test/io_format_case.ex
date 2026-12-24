# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.IoFormatCase do
  @moduledoc """
  What a format of a file keeps (`MishkaCommerce.Plugin.IoFormat`), beside the contract of every plugin:

      defmodule MyShop.TabFileTest do
        use MishkaCommerce.Test.IoFormatCase, plugin: MyShop.TabFile, async: true
      end

  A file with letters of every kind is written, and when the format reads too, it gives back what it wrote, wherever the file is cut
  into pieces. Then a store with a product takes its list out in the format, and another store is not offered it.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  import MishkaCommerce.Test.{Catalogue, Io, World}

  alias MishkaCommerce.Io.Formats

  @columns ["name", "note", "count"]
  @rows [
    ["Mug", "", 3],
    ["=1+1", "'=quoted", 0],
    [~s(A "large", one), "two\nlines", -4],
    ["کاسه", "a\tb;c|d", nil],
    ["-28", "@name <b>&amp;</b> \\ {}", 1_000_000]
  ]

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it writes a file of any letters", &writes/1},
      {"it reads back what it wrote, however the file is cut", &reads/1},
      {"the store that has it is offered it, and its file has every product", &offers/1}
    ]
  end

  defp file(plugin) do
    rows = for {cells, index} <- Enum.with_index(@rows), do: plugin.row(@columns, cells, index)
    IO.iodata_to_binary([edge(plugin, :open), rows, edge(plugin, :close)])
  end

  defp edge(plugin, edge),
    do: if(function_exported?(plugin, edge, 1), do: apply(plugin, edge, [@columns]), else: "")

  defp writes(%{plugin: plugin}), do: assert(plugin |> file() |> byte_size() > 0)

  defp reads(%{plugin: plugin}) do
    if function_exported?(plugin, :read, 1) do
      text = file(plugin)

      for size <- [1, 7, byte_size(text)],
          do: text |> pieces(size) |> plugin.read() |> same_rows()
    end
  end

  defp same_rows(read) do
    {lines, cells} = Enum.unzip(read)

    assert cells ==
             Enum.map(
               @rows,
               &Map.new(Enum.zip(@columns, Enum.map(&1, fn cell -> to_string(cell) end)))
             )

    assert Enum.all?(lines, &(is_integer(&1) and &1 > 0))
  end

  defp pieces(text, size) do
    Stream.unfold(text, fn
      "" -> nil
      rest when byte_size(rest) <= size -> {rest, ""}
      <<piece::binary-size(^size), rest::binary>> -> {piece, rest}
    end)
  end

  defp offers(%{plugin: plugin, other: %{site: other}}) do
    world = world() |> store(:kiln) |> plug_in(plugin) |> person(:owner) |> live(:mug)
    key = plugin.info().key

    assert {:ok, ^plugin} = Formats.fetch(key, site_id(world))
    if !plugin.__contract_values__().always_on, do: assert(Formats.fetch(key, other.id) == :error)
    assert exported(world, "products", format: key) != ""
  end
end
