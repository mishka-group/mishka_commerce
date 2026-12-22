# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Samples do
  @moduledoc """
  The currencies the sample stores show their prices in, at the design's rates
  (`MishkaCommerce.Dev.Samples`, the topic `currencies`).
  """

  alias MishkaCommerce.Dev.Samples
  alias MishkaCommerce.Store.ShownCurrency

  @doc "Makes the ones the store has not."
  @spec run(MishkaCommerce.Dev.Sample.t()) :: Samples.filled()
  def run(sample) do
    Samples.fill(sample, "currencies", ShownCurrency, {"code", :code}, fn row ->
      MishkaCommerce.show_currency!(Map.take(row, ["code", "rate"]),
        tenant: sample.site_id,
        actor: sample.actor
      )
    end)
  end
end
