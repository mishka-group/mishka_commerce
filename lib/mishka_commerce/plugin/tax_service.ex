# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.TaxService do
  @moduledoc """
  What works the tax of a cart out. Commerce ships one, the tax service of the store's payment provider
  (`MishkaCommerce.Pay.TaxServices.OfProvider`); a plugin brings another.

      defmodule MyShop.FixedTax do
        use MishkaCommerce.Plugin.TaxService,
          key: "my_shop.fixed_tax",
          label: "Fixed tax",
          summary: "One rate for every order.",
          priority: 10

        @impl true
        def state(_site_id), do: :on

        @impl true
        def calculate(request), do: ...

        @impl true
        def record(_answer, _reference), do: :ok
      end

  A store uses the first one, by priority, whose `state/1` is `:on`. `calculate/1` runs while a buyer waits,
  before the order: it only counts, and writes nothing. `record/2` tells the service of a sale that was paid,
  once for each `reference`. `MishkaCommerce.Test.TaxServiceCase` proves one.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}
  alias MishkaCommerce.Pay.{TaxAnswer, TaxRequest}

  guardedstruct using: {__MODULE__, :joins} do
    callback :state, [site_id :: String.t()], :on | {:off, String.t()},
      doc: "Whether it can count for the store now, or a sentence that says why not."

    callback :calculate, [request :: TaxRequest.t()], {:ok, TaxAnswer.t()} | {:error, String.t()},
      doc: "The tax of each line."

    callback :basis, [site_id :: String.t()], term(),
      doc:
        "Everything it counts with now beside the cart: the account, its keys, the places. A kept answer is asked again when it changes. A service whose rates can change gives it.",
      optional: true

    callback :record,
             [answer :: TaxAnswer.t(), reference :: String.t()],
             :ok | {:error, String.t()},
             doc:
               "Writes a paid sale in the service's own reports. The answer has no `ref` when a person changed the order and kept its rate: the service never counted that tax."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.tax_services()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
