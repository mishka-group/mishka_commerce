# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.OrderDocumentCase do
  @moduledoc """
  What every plugin that adds papers to an order keeps (`MishkaCommerce.Plugin.OrderDocument`), as one line:

      defmodule MyShop.GiftLetterTest do
        use MishkaCommerce.Test.OrderDocumentCase, plugin: MyShop.GiftLetter, async: true
      end

  On top of what every plugin of Commerce keeps (`MishkaCommerce.Test.PluginCase`) it proves that `of/2` answers for an order that
  was just placed, one that is paid, a test order and one that costs nothing, each time with papers the page can show, and that it
  answers the same when it is asked twice.
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Orders.Facts
  alias MishkaCommerce.Plugin.OrderDocument.Paper

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks, do: [{"answers with papers the page can show, for any order", &answers/1}]

  @cost Money.new(:EUR, 20)
  @nothing Money.new(:EUR, 0)
  @orders [
    %{payment_state: :awaiting, state: :open, step: "placed"},
    %{payment_state: :paid, state: :open, step: "paid", paid: @cost},
    %{payment_state: :paid, state: :done, step: "delivered", paid: @cost},
    %{payment_state: :paid, state: :open, step: "paid", test: true},
    %{payment_state: :paid, state: :open, step: "paid", total: @nothing}
  ]

  defp answers(%{plugin: plugin}) do
    site_id = Ecto.UUID.generate()

    for order <- @orders do
      facts = facts(order)
      papers = plugin.of(facts, site_id)
      assert is_list(papers), "of/2 answers with a list, and gave #{inspect(papers)}"
      assert plugin.of(facts, site_id) == papers

      for paper <- papers, do: assert({:ok, %Paper{}} = Paper.builder(paper))
    end
  end

  defp facts(order) do
    {:ok, facts} =
      %{
        id: Ecto.UUID.generate(),
        number: "KC-10001",
        currency: "EUR",
        items: @cost,
        total: @cost,
        discount: @nothing,
        delivery_price: @nothing,
        tax_total: @nothing,
        credit: @nothing,
        paid: @nothing,
        refunded: @nothing,
        placed_at: DateTime.utc_now(),
        lines: [%{reference: "one", sku: "MUG-1", quantity: 2, total: @cost}]
      }
      |> Map.merge(order)
      |> Facts.builder()

    facts
  end
end
