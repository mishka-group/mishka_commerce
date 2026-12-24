# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.RulePartCase do
  @moduledoc """
  What every part of a rule keeps (`MishkaCommerce.Plugin.RulePart`), ours and anybody's, as one line:

      defmodule MyShop.HeavyTest do
        use MishkaCommerce.Test.RulePartCase, plugin: MyShop.Heavy, op: "over", value: 20, async: true
      end

  On top of what every plugin of Commerce keeps (`MishkaCommerce.Test.PluginCase`) it proves that:

    * what it asks a seller is something the form can draw, and the `op` and `value` given fit it;
    * a rule can be made of it, and not once its switch is off;
    * a condition is a question the database answers, and a value written as SQL is a value;
    * a step runs on a record of a store of its own, twice for one run, and answers `:ok` or a sentence.
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  import MishkaCommerce.Test.Catalogue, only: [live: 2]
  import MishkaCommerce.Test.Sales, only: [sold: 2]
  import MishkaCommerce.Test.World, only: [world: 0, thing: 2]

  alias MishkaCommerce.Custom.{RuleParts, RuleRun, Steps}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.Conditions

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"a rule can be made of it while its switch is on", &made/1},
      {"it does what a rule needs of it", &works/1}
    ]
  end

  defp made(%{plugin: plugin, store: %{site: %{id: site_id}} = store} = checked) do
    %{part: kind, key: key} = plugin.__contract_values__()
    row = Conditions.condition(checked)

    assert plugin.asks(site_id).kind in [:number, :money, :text, :choice, :none]
    assert MishkaCommerce.Conditions.problem([row], offered(kind, checked)) == nil

    :ok = Test.switch!(store, key, false)
    refute Enum.any?(offered(kind, checked), &(&1.key == key))
    :ok = Test.switch!(store, key, true)
  end

  defp offered(:condition, %{store: store} = checked),
    do: RuleParts.asked(event(checked), store.site.id)

  defp offered(:step, %{store: store} = checked),
    do: RuleParts.done(event(checked), store.site.id)

  defp event(%{plugin: plugin}) do
    case plugin.__contract_values__().about do
      :order -> "order.paid"
      :product -> "product.updated"
    end
  end

  defp works(%{plugin: plugin} = checked) do
    record = record(checked)

    case plugin.__contract_values__().part do
      :condition -> asked(checked, record)
      :step -> done(checked, record)
    end
  end

  defp record(%{store: store} = checked) do
    here = %{world() | stores: %{here: store}, here: :here}

    if event(checked) == "order.paid",
      do: here |> sold(:order) |> thing(:order),
      else: here |> live(:mug) |> thing(:mug)
  end

  defp asked(%{store: %{site: %{id: site_id}}} = checked, record) do
    count = &(checked |> event() |> RuleParts.fits([&1], site_id) |> Ash.count!())
    found = checked |> event() |> RuleParts.fits([Conditions.condition(checked)], site_id)
    assert Enum.all?(Ash.read!(found), &(&1.id == record.id))
    Conditions.value_only!(checked, count)
  end

  defp done(%{store: %{site: %{id: site_id}}} = checked, record) do
    run = %RuleRun{
      id: Ash.UUIDv7.generate(),
      site_id: site_id,
      event: event(checked),
      subject: checked.plugin.__contract_values__().about,
      record_id: record.id
    }

    for _twice <- 1..2 do
      case Steps.run(Conditions.condition(checked), run, record, "A rule") do
        {:ok, :done} -> :ok
        {:error, sentence} -> assert String.trim(sentence) != ""
      end
    end
  end
end
