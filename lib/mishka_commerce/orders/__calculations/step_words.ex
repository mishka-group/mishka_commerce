# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Calculations.StepWords do
  @moduledoc """
  What a step is called (`say: :label`), what it was called first (`say: :first`), what brings an order to it
  (`say: :reached`) and whether orders go through it now (`say: :on`). The words of a core step and of a plugin's are translated for whoever reads.
  """

  use Ash.Resource.Calculation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Orders.Flow
  alias MishkaCommerce.Plugin.FlowStep
  alias MishkaCommerce.Plugins

  @impl true
  def load(_query, _opts, _context),
    do: [:key, :kind, :name, :first_name, :removed_at, :site_id]

  @impl true
  def calculate(steps, opts, _context), do: Enum.map(steps, &say(opts[:say], &1))

  defp say(:label, %{name: nil} = step), do: say(:first, step)
  defp say(:label, %{name: name}), do: name
  defp say(:first, %{kind: :core, key: key}), do: Flow.first_name(key)

  defp say(:first, %{kind: :plugin, key: key, first_name: kept}) do
    case plugin(key) do
      nil -> kept
      plugin -> plugin.info().label
    end
  end

  defp say(:first, %{name: name, first_name: first}), do: name || first
  defp say(:reached, %{kind: :core, key: key}), do: Flow.reached_when(key)
  defp say(:reached, %{kind: :store}), do: gettext("somebody marks it done")

  defp say(:reached, %{key: key}) do
    plugin = plugin(key)
    plugin && plugin.info().reached_when
  end

  defp say(:on, %{removed_at: %DateTime{}}), do: false

  defp say(:on, %{kind: :plugin, key: key, site_id: site_id}),
    do: match?({:ok, _plugin}, Plugins.fetch(FlowStep, key, site_id))

  defp say(:on, _step), do: true

  defp plugin(key),
    do: Enum.find(Plugins.installed(FlowStep), &(&1.__contract_values__().key == key))
end
