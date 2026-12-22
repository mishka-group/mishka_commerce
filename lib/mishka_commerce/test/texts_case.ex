# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.TextsCase do
  @moduledoc """
  What a plugin that counts the texts of a store keeps (`MishkaCommerce.Plugin.Texts`), beside the contract of every
  plugin:

      defmodule MyShop.GiftTextsTest do
        use MishkaCommerce.Test.TextsCase, plugin: MyShop.GiftTexts, rows: {__MODULE__, :gifts}, async: true

        def gifts(store), do: ...
      end

  `rows:` makes something to count in the store it is given. Each language is counted once for all, none is written more
  often than there is something to write, what is listed as missing is no more than was asked for, and the other store
  is not counted.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  @languages ["en", "es"]

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it counts what is written in each language, of one store", &counts/1},
      {"it lists what is missing, no more than asked for", &missing/1}
    ]
  end

  defp counts(%{plugin: plugin, store: store, other: other} = checked) do
    before = plugin.counts(other.site.id, @languages)
    made(checked)
    counted = plugin.counts(store.site.id, @languages)

    assert counted |> Map.keys() |> Enum.sort() == @languages
    for {_language, {written, all}} <- counted, do: assert(written in 0..all)
    assert plugin.counts(other.site.id, @languages) == before
  end

  defp missing(%{plugin: plugin, store: store} = checked) do
    made(checked)
    assert store.site.id |> plugin.missing("es", 1) |> Enum.drop(1) == []

    for gap <- plugin.missing(store.site.id, "es", 50) do
      assert %{id: id, name: name, what: what, state: state, path: path} = gap
      assert Enum.all?([id, name, what], &is_binary/1)
      assert state in [:not_started, :partly]
      assert String.starts_with?(path || "/", "/")
    end
  end

  defp made(%{rows: {module, function}, store: store}), do: apply(module, function, [store])
  defp made(_nothing_to_make), do: :ok
end
