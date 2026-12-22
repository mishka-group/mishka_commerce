# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.GiftTexts do
  @moduledoc "The words on the shop's gift cards, in each language."

  use MishkaCommerce.Plugin.Texts,
    key: "my_shop.gift_texts",
    label: "Gift cards",
    summary: "The words on the gift cards.",
    order: 60

  @cards [
    %{id: "birthday", name: "Birthday", written: ["en", "es"]},
    %{id: "thanks", name: "Thank you", written: ["en"]}
  ]

  @impl true
  def counts(_site_id, languages),
    do: Map.new(languages, &{&1, {length(@cards) - length(gaps(&1)), length(@cards)}})

  @impl true
  def missing(_site_id, language, limit) do
    for %{id: id, name: name} <- language |> gaps() |> Enum.take(limit),
        do: %{id: id, name: name, what: "Greeting", state: :not_started, path: nil}
  end

  defp gaps(language), do: Enum.reject(@cards, &(language in &1.written))
end
