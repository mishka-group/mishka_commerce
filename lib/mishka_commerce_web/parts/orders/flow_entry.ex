# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.FlowEntry do
  @moduledoc "What the card of a step says (`MishkaCommerce.Orders.FlowRow` in `StepCards`)."

  alias MishkaCommerceWeb.Parts.Orders.FlowWords
  alias MishkaCommerceWeb.Shared.Pages

  @tones %{core: :mute, plugin: :info, store: :ok}

  @doc "The card of `row`. The one the page has open is the `\"step\"` of the table's path."
  @spec entry(map(), map()) :: map()
  def entry(row, state) do
    {source, _about} = FlowWords.source(row.kind)

    %{
      name: row.name,
      icon: row.icon,
      tone: tone(row.kind),
      who: FlowWords.who(row.who),
      target: FlowWords.target(row.target_hours),
      waiting: FlowWords.waiting(row.waiting, row.last),
      waiting_path:
        if(row.waiting > 0,
          do: Pages.path("/commerce/orders", orders_filter_mark: "step:" <> row.key)
        ),
      quiet?: row.waiting == 0,
      source: source,
      source_tone: tone(row.kind),
      selected?: open(state) == row.key
    }
  end

  defp open(%{path_params: %{"step" => key}}), do: key
  defp open(_no_card_open), do: nil

  @doc "The colour of where a step comes from."
  @spec tone(:core | :plugin | :store) :: atom()
  def tone(kind), do: Map.fetch!(@tones, kind)
end
