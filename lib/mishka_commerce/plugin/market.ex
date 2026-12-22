# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Market do
  @moduledoc """
  A plugin of the Money card of Languages and currencies (`commerce:languages:markets`): one that knows
  the rates of the day, one that has prices of its own for a country, or both.

      defmodule MyShop.BankRates do
        use MishkaCommerce.Plugin.Market,
          key: "my_shop.bank_rates",
          label: "Rates of the central bank",
          summary: "Takes the rates of the day from the bank."

        @impl true
        def rates("EUR", _site_id),
          do: %{"USD" => %{rate: Decimal.new("1.0842"), at: ~U[2026-12-22 15:00:00Z]}}

        def rates(_base, _site_id), do: %{}
      end

  `rates/2` answers what one unit of `base`, the currency the store charges in, is in others, as
  `%{code => %{rate: Decimal, at: DateTime}}`. **It is asked while a page of the shop is drawn**, so it
  answers from what the plugin has at hand, and fetches in a job of its own. One that fails is left out
  (`MishkaCommerce.Store.Helpers.Rates`), and the store's typed rates go on.

  With `component:` the plugin has a part of its own under the currencies, a LiveComponent given `id`
  and `context` (`%{site_id: _, site_name: _, actor: _}`), such as a list of prices for one country.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    field :component, module(),
      doc: "The LiveComponent it has in the Money card, given `id` and `context`."

    callback :rates,
             [base :: String.t(), site_id :: String.t()],
             %{String.t() => %{rate: Decimal.t(), at: DateTime.t()}},
             doc: "What one unit of `base` is in the currencies it knows.",
             optional: true
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.languages_markets()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
