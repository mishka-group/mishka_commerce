# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.SearchSourceCase do
  @moduledoc """
  What a search of a plugin keeps (`MishkaCommerce.Plugin.SearchSource`), beside the contract of every plugin:

      defmodule MyShop.FastSearchTest do
        use MishkaCommerce.Test.SearchSourceCase, plugin: MyShop.FastSearch, async: true
      end

  Whatever is typed, it answers ids or `:pass`, no more than were asked, within the time a buyer waits.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Storefront.SearchSources

  @typed ["mug", "a", "'; --", "( & | !", "ماگ", String.duplicate("long ", 20)]

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks, do: [{"it answers ids or passes, in time", &answers/1}]

  defp answers(%{plugin: plugin, store: %{site: site}}) do
    for words <- @typed do
      asked = %{words: words, language: "en", limit: 5}
      {took, answer} = :timer.tc(fn -> plugin.search(asked, site.id) end, :millisecond)

      case answer do
        :pass ->
          :ok

        {:ok, ids} ->
          assert Enum.count_until(ids, 6) <= 5 and
                   Enum.all?(ids, &match?({:ok, _id}, Ecto.UUID.cast(&1)))
      end

      assert took < SearchSources.limit(), "#{inspect(words)} took #{took} ms"
    end
  end
end
