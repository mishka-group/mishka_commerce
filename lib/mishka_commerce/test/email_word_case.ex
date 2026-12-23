# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.EmailWordCase do
  @moduledoc """
  What a word in braces of a plugin keeps (`MishkaCommerce.Plugin.EmailWord`), beside the contract of every plugin:

      defmodule MyShop.PointsTest do
        use MishkaCommerce.Test.EmailWordCase, plugin: MyShop.Points, async: true
      end

  A buyer nobody knows gets a text for it, not a failure; the emails it is for know it, those of another store do not; and it takes
  no word of Commerce.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Mail.{Braces, Kind}

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"a buyer nobody knows gets a text for it", &stranger/1},
      {"the emails of its store know it, and no other", &known/1}
    ]
  end

  defp stranger(%{plugin: plugin, store: %{site: site}}) do
    for kind <- emails(plugin, site.id) do
      about = %{email: kind.key, language: "en", customer_id: nil, order: nil}
      assert {:ok, text} = plugin.value(about, site.id)
      assert is_binary(text)
    end
  end

  defp known(%{plugin: plugin, store: %{site: site}, other: %{site: other}}) do
    word = plugin.info().word
    assert [_one | _more] = emails(plugin, site.id)

    for kind <- emails(plugin, site.id) do
      assert word in Braces.known(kind, site.id)
      refute word in Braces.known(kind, other.id)
    end
  end

  defp emails(plugin, site_id),
    do: Enum.filter(Kind.all(site_id), &(plugin in Braces.brought(&1, site_id)))
end
