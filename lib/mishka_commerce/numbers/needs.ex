# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Needs do
  @moduledoc """
  What waits for a person: the one list the card "Needs you" of the Overview and the bell of the top bar show
  (`MishkaCommerce.Numbers.Hooks.TopbarNeeds`).

  Its lines come from the plugins of the kind `MishkaCommerce.Plugin.Need`, those of Commerce's own areas and anybody's, asked for
  the store of the person, each only when they hold a permission it names. A plugin that fails, or a line that does not fit
  `MishkaCommerce.Numbers.Need`, is left out and counts in the plugin's health.
  """

  alias MishkaCmsCore.Settings
  alias MishkaCommerce.{Failure, Plugins}
  alias MishkaCommerce.Numbers.Need
  alias MishkaCommerce.Plugin

  @doc "The lines for `user`, the ones that press most first."
  @spec of(map()) :: [Need.t()]
  def of(%{site_id: site_id} = user) do
    Plugin.Need
    |> Plugins.all(site_id)
    |> Enum.filter(&asked?(&1.__contract_values__(), user))
    |> Enum.flat_map(&lines(&1, user))
    |> Enum.sort_by(&{&1.priority, &1.id})
  end

  @doc "How many things wait."
  @spec count([Need.t()]) :: non_neg_integer()
  def count(needs), do: Enum.sum_by(needs, & &1.count)

  defp asked?(%{permissions: []}, _user), do: true
  defp asked?(%{permissions: names}, user), do: Settings.permitted?(%{permission: names}, user)

  defp lines(plugin, user) do
    %{key: key} = plugin.__contract_values__()

    case Failure.guarded(plugin, :lines, [user]) do
      {:ok, lines} when is_list(lines) -> Enum.flat_map(lines, &line(&1, key))
      _nothing_to_show -> []
    end
  end

  defp line(%{} = line, key) do
    case Need.builder(line) do
      {:ok, %Need{count: count} = need} when count > 0 -> [%{need | id: "#{key}-#{need.id}"}]
      _wrong_or_none -> []
    end
  end

  defp line(_wrong, _key), do: []
end
