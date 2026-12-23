# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.PolicyPageCase do
  @moduledoc """
  What a page of rules keeps (`MishkaCommerce.Plugin.PolicyPage`), beside the contract of every plugin:

      defmodule MyShop.CookiePolicyTest do
        use MishkaCommerce.Test.PolicyPageCase, plugin: MyShop.CookiePolicy, async: true
      end

  It has a text to start from in every language asked, for a store with no mail address too, in parts with a title each.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  @links ["footer", "checkout", "emails"]

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it has a text to start from in every language", &writes/1},
      {"it says where the shop links to it", &linked/1}
    ]
  end

  defp writes(%{plugin: plugin}) do
    for language <- ["en", "fa", "xx"], email <- [nil, "shop@example.com"] do
      parts =
        plugin.text(%{name: "Oak & <Ash>", language: language, email: email, seller: "Oak BV"})

      assert [_ | _] = parts

      for %{title: title, text: text} <- parts,
          do: assert(is_binary(title) and String.trim(text) != "")
    end
  end

  defp linked(%{plugin: plugin}), do: assert(plugin.info().links -- @links == [])
end
