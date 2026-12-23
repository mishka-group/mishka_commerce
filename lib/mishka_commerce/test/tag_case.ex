# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.TagCase do
  @moduledoc """
  What a tag keeps (`MishkaCommerce.Plugin.Tag`), beside the contract of every plugin:

      defmodule MyShop.AnalyticsTest do
        use MishkaCommerce.Test.TagCase, plugin: MyShop.Analytics, async: true
      end

  For each kind of page it answers nothing, or a script by an `https` address with plain attributes.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  @kinds [nil, "commerce:shop", "commerce:product", "commerce:collection"]

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks, do: [{"it loads a script by its address, or nothing", &loads/1}]

  defp loads(%{plugin: plugin, store: %{site: site}}) do
    for kind <- @kinds,
        do: %{site_id: site.id, kind: kind, id: nil} |> plugin.script() |> safe()
  end

  defp safe(nil), do: :ok

  defp safe(%{src: src, data: data}) do
    assert %URI{scheme: "https", host: host} = URI.parse(src)
    assert is_binary(host) and host != ""
    for {name, value} <- data, do: assert(name =~ ~r/^[a-z][a-z0-9-]*$/ and is_binary(value))
  end
end
