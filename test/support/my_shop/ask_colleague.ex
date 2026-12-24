# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.AskColleague do
  @moduledoc "Asks a colleague to look at the order, for the \"then\" of a rule."

  use MishkaCommerce.Plugin.RulePart,
    part: :step,
    key: "my_shop.ask_colleague",
    label: "Ask a colleague",
    summary: "Writes their name into the history of the order.",
    icon: "user"

  @impl true
  def asks(_site_id), do: %{kind: :text}

  @impl true
  def run(colleague, %{order: order, context: context}, site_id) do
    opts = [tenant: site_id, authorize?: false, context: context]

    case MishkaCommerce.note_on_order(order.id, "#{colleague}, please look at it", opts) do
      {:ok, _note} -> :ok
      {:error, _error} -> {:error, "The note could not be written."}
    end
  end
end
