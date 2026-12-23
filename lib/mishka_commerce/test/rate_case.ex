# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.RateCase do
  @moduledoc """
  What every rate of a plugin's own keeps (`MishkaCommerce.Plugin.Rate`), as one line:

      defmodule MyShop.ByItemTest do
        use MishkaCommerce.Test.RateCase,
          plugin: MyShop.ByItem,
          data: %{"each_minor" => 200},
          async: true
      end

  On top of what every plugin of Commerce keeps (`MishkaCommerce.Test.PluginCase`) it proves that:

    * what the seller fills in is a guarded struct that takes the data given and holds no secret, or nothing;
    * it says its price in words;
    * it answers a whole number, or that it does not take the cart, for a light cart, a heavy one and one with a product that
      has no weight, of a currency with cents and of one without;
    * the same cart costs the same twice.
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Delivery.Request
  alias MishkaCommerce.Helpers.Secret

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"what a seller fills in is a guarded struct with no secret", &fields/1},
      {"it says its price", &words/1},
      {"it answers a whole number, the same one twice", &price/1}
    ]
  end

  defp fields(%{plugin: plugin} = checked) do
    fields = plugin.fields()

    if fields do
      assert {:ok, _kept} = fields.builder(data(checked))
      assert Secret.names(fields) == []
    else
      assert data(checked) == %{}, "#{inspect(plugin)} asks for nothing, so it is given nothing"
    end
  end

  defp words(%{plugin: plugin} = checked) do
    for currency <- ["USD", "JPY"] do
      words = plugin.words(data(checked), currency)
      assert is_binary(words) and String.trim(words) != ""
    end
  end

  defp price(%{plugin: plugin, store: store} = checked) do
    for currency <- ["USD", "JPY"], grams <- [200, 12_000, nil] do
      request = request(store, currency, grams)
      answer = plugin.price(data(checked), request)
      assert answer == plugin.price(data(checked), request)

      case answer do
        :none -> :ok
        {:needs, what} -> assert what in [:postcode, :address]
        {:ok, minor} -> assert is_integer(minor) and minor >= 0
      end
    end
  end

  @doc "A request of the store for two items, of a weight together, or of none that anybody wrote."
  @spec request(map(), String.t(), non_neg_integer() | nil) :: Request.t()
  def request(%{site: %{id: site_id}}, currency, grams) do
    {:ok, request} =
      Request.builder(%{
        site_id: site_id,
        currency: currency,
        country: "US",
        postcode: "97214",
        lines: [%{quantity: 2, unit_minor: 2_400, weight_grams: grams && div(grams, 2)}]
      })

    request
  end

  defp data(checked), do: Map.get(checked, :data, %{})
end
