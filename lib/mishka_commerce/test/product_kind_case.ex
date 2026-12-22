# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.ProductKindCase do
  @moduledoc """
  What every product kind keeps (`MishkaCommerce.Plugin.ProductKind`), ours and anybody's, as one line:

      defmodule MyShop.LicenceTest do
        use MishkaCommerce.Test.ProductKindCase,
          plugin: MyShop.Licence,
          product_data: %{"seats" => 3},
          async: true
      end

  On top of what every plugin of Commerce keeps (`MishkaCommerce.Test.PluginCase`) it sells a line of two
  units and proves that:

    * what the kind keeps for a product and a variant is a guarded struct that takes the data given;
    * it answers what a cart asks, and a refusal has a sentence;
    * a line is handed out once: fulfilled again, it answers the same reference and the same parts;
    * a line taken back in full has nothing left to open or copy, and a second time changes nothing;
    * a line with one unit taken back is still done;
    * a line given back is as it was;
    * it hands over what it keeps about a buyer, and nothing once they are forgotten.

  `product_data:` and `variant_data:` are what the kind keeps for the product and the variant that are
  sold. `line:` is a `{module, function}` given the line that makes ready what the plugin needs for it, and
  answers the line.
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Plugin.ProductKind.{Buyer, Line, Part, Sold}

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"what it keeps for a product is a guarded struct", &sections/1},
      {"it answers what a cart asks", &asked/1},
      {"a paid line is handed out once", &fulfilled/1},
      {"a line taken back in full gives nothing any more", &revoked/1},
      {"a line with one unit taken back is still done", &partly_revoked/1},
      {"a line given back is as it was", &restored/1},
      {"it hands over what it keeps about a buyer, and forgets them", &forgotten/1}
    ]
  end

  defp sections(%{plugin: plugin} = checked) do
    for {of, data} <- [product: data(checked, :product), variant: data(checked, :variant)] do
      case plugin.editor_section(of) do
        nil ->
          assert data == %{},
                 "#{inspect(plugin)} keeps nothing for a #{of}, so it is given nothing"

        section ->
          assert Code.ensure_loaded?(section) and function_exported?(section, :builder, 1)
          assert {:ok, _kept} = section.builder(data)
      end
    end
  end

  defp asked(%{plugin: plugin} = checked) do
    sold = sold(checked)
    assert is_boolean(plugin.needs_delivery?(sold))
    assert is_boolean(plugin.tracks_stock?(sold))

    case plugin.can_sell(sold, 1) do
      :ok -> :ok
      {:refuse, sentence} -> assert is_binary(sentence) and String.trim(sentence) != ""
    end
  end

  defp fulfilled(%{plugin: plugin} = checked) do
    {line, buyer} = done(checked)

    assert {:ok, line.ref} == plugin.fulfil(line, buyer)
    assert %{state: :done} = plugin.line_state(line)

    parts = plugin.buyer_parts(line, buyer)
    assert parts == plugin.buyer_parts(line, buyer)

    for part <- parts do
      assert %Part{type: type, label: label, value: value} = part
      assert type in [:link, :code, :text]
      assert String.trim(label) != "" and String.trim(value) != ""
    end
  end

  defp revoked(%{plugin: plugin} = checked) do
    {line, buyer} = done(checked)

    for _twice <- 1..2 do
      assert :ok = plugin.revoke(line, line.quantity, :refunded)
      assert %{state: :revoked} = plugin.line_state(line)
      assert Enum.all?(plugin.buyer_parts(line, buyer), &(&1.type == :text))
    end
  end

  defp partly_revoked(%{plugin: plugin} = checked) do
    {line, _buyer} = done(checked)
    assert :ok = plugin.revoke(line, 1, :refunded)
    assert %{state: :done} = plugin.line_state(line)
  end

  defp restored(%{plugin: plugin} = checked) do
    {line, buyer} = done(checked)
    parts = plugin.buyer_parts(line, buyer)
    assert :ok = plugin.revoke(line, line.quantity, :dispute_lost)

    for _twice <- 1..2 do
      assert :ok = plugin.restore(line, line.quantity)
      assert %{state: :done} = plugin.line_state(line)
      assert plugin.buyer_parts(line, buyer) == parts
    end
  end

  defp forgotten(%{plugin: plugin, store: %{site: %{id: site_id}}} = checked) do
    {_line, buyer} = done(checked)
    assert {:ok, kept} = plugin.export(buyer, site_id)
    assert Enum.all?(kept, &is_map/1)

    for _twice <- 1..2 do
      assert :ok = plugin.erase(buyer, site_id)
      assert {:ok, []} = plugin.export(buyer, site_id)
    end
  end

  defp done(%{plugin: plugin} = checked) do
    buyer = buyer()
    line = line(checked)
    assert {:ok, ref} = plugin.fulfil(line, buyer)
    assert is_binary(ref) and ref != ""
    {%{line | ref: ref}, buyer}
  end

  @doc "What is sold, of the kind of `plugin`, with the data of the `use` line."
  @spec sold(map()) :: Sold.t()
  def sold(%{plugin: plugin, store: %{site: %{id: site_id}}} = checked) do
    {:ok, sold} =
      Sold.builder(%{
        site_id: site_id,
        kind: plugin.__contract_values__().key,
        product_id: Ash.UUIDv7.generate(),
        variant_id: Ash.UUIDv7.generate(),
        sku: "TEST-1",
        name: "A test product",
        product_data: data(checked, :product),
        variant_data: data(checked, :variant)
      })

    sold
  end

  defp data(checked, :product), do: Map.get(checked, :product_data, %{})
  defp data(checked, :variant), do: Map.get(checked, :variant_data, %{})

  defp line(checked) do
    sold = sold(checked)

    {:ok, line} =
      Line.builder(%{
        id: Ash.UUIDv7.generate(),
        site_id: sold.site_id,
        order_id: Ash.UUIDv7.generate(),
        order_number: "TES-1001",
        sold: sold,
        quantity: 2,
        paid_at: DateTime.utc_now()
      })

    ready(line, checked[:line])
  end

  defp ready(line, nil), do: line
  defp ready(line, {module, function}), do: apply(module, function, [line])

  defp buyer do
    {:ok, buyer} =
      Buyer.builder(%{
        email: "buyer#{System.unique_integer([:positive])}@example.com",
        name: "A Buyer",
        language: "en"
      })

    buyer
  end
end
