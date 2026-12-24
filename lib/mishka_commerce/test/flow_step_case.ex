# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.FlowStepCase do
  @moduledoc """
  What a step a plugin adds to the flow keeps (`MishkaCommerce.Plugin.FlowStep`), beside what every plugin does
  (`MishkaCommerce.Test.PluginCase`):

      defmodule MyShop.PickedTest do
        use MishkaCommerce.Test.FlowStepCase, plugin: MyShop.Picked, async: true
      end

  It proves that:

    * the step stands in the flow of a store whose switch is on, after Paid and before the last one, once;
    * it leaves the flow with its switch, and comes back to its place;
    * `ready/2` lets an order go on, or refuses with a sentence.

  `order:` is a map of what the order has besides one line, for a step that looks at more
  (`MishkaCommerce.Orders.Facts`).
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  @nothing [:discount, :delivery_price, :tax_total, :credit, :refunded]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Orders.{Facts, Flow}
  alias MishkaCommerce.Plugin.FlowStep
  alias MishkaCommerce.Test

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it stands in the flow while its switch is on", &stands/1},
      {"it lets an order go on, or says why not", &answers/1}
    ]
  end

  defp stands(%{plugin: plugin, store: %{site: %{id: site_id}} = store}) do
    key = plugin.__contract_values__().key
    :ok = Test.plug_in(store, plugin)
    with_it = in_flow(site_id)

    assert Enum.count(with_it, &(&1 == key)) == 1
    assert ["placed", "paid" | _later] = with_it
    assert List.last(with_it) == List.last(Flow.core())

    :ok = Test.switch!(store, key, false)
    assert in_flow(site_id) == List.delete(with_it, key)

    :ok = Test.switch!(store, key, true)
    assert in_flow(site_id) == with_it
  end

  defp in_flow(site_id), do: for(%{key: key} <- Flow.steps(site_id), do: key)

  defp answers(
         %{plugin: plugin, store: %{site: %{id: site_id}, profile: profile} = store} = checked
       ) do
    :ok = Test.plug_in(store, plugin)
    cost = Amount.of(profile.currency, 10)
    line = %{reference: "one", sku: "MUG-1", quantity: 1, total: cost}

    {:ok, facts} =
      %{
        id: Ash.UUID.generate(),
        currency: profile.currency,
        items: cost,
        total: cost,
        paid: cost
      }
      |> Map.merge(Map.new(@nothing, &{&1, Amount.of(profile.currency, 0)}))
      |> Map.merge(%{lines: [line], step: "paid", payment_state: :paid})
      |> Map.merge(Map.get(checked, :order, %{}))
      |> Facts.builder()

    step = %{kind: :plugin, key: plugin.__contract_values__().key}

    case FlowStep.ready(step, facts, site_id) do
      :ok -> :ok
      {:refuse, sentence} -> assert String.trim(sentence) != ""
    end
  end
end
