# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.ReturnKindCase do
  @moduledoc """
  What a reason to send something back (`MishkaCommerce.Plugin.ReturnReason`) and a way it comes back
  (`MishkaCommerce.Plugin.ReturnWay`) keep, beside the contract of every plugin:

      defmodule MyShop.TooLoudTest do
        use MishkaCommerce.Test.ReturnKindCase, plugin: MyShop.TooLoud, async: true
      end

  A store that has it on offers it, one that switched it off does not, and what it says about a line or a store is of the shape the
  page takes.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Plugin.{ReturnReason, ReturnWay}
  alias MishkaCommerce.Returns.{Reasons, Ways}
  alias MishkaCommerce.Test

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"a store that has it on offers it, and no other", &offered/1},
      {"what it answers is what the page takes", &answers/1}
    ]
  end

  defp offered(%{plugin: plugin, store: store}) do
    key = plugin.info().key
    Test.switch!(store, key, true)
    if !quiet?(plugin, store.site.id), do: assert(key in keys(plugin, store.site.id))
    Test.switch!(store, key, false)
    refute key in keys(plugin, store.site.id)
  end

  defp quiet?(plugin, site_id),
    do: function_exported?(plugin, :offered?, 1) and plugin.offered?(site_id) == false

  defp keys(plugin, site_id) do
    case plugin.info() do
      %ReturnReason{} -> site_id |> Reasons.all() |> Enum.map(& &1.key)
      %ReturnWay{} -> site_id |> Ways.offered() |> Enum.map(& &1.key)
    end
  end

  defp answers(%{plugin: plugin, store: store}) do
    line = %{order_id: nil, product_id: nil, variant_id: nil, quantity: 1, days: 1}

    if function_exported?(plugin, :refuse, 2) do
      with answer when answer != nil <- plugin.refuse(line, store.site.id),
           do: assert(is_binary(answer) and answer != "")
    end

    if function_exported?(plugin, :offered?, 1),
      do: assert(is_boolean(plugin.offered?(store.site.id)))

    assert plugin.info().__struct__ in [ReturnReason, ReturnWay]
  end
end
