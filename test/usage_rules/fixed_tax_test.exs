# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.FixedTaxTest do
  use MishkaCommerce.Test.TaxServiceCase,
    plugin: MyShop.FixedTax,
    ready: {__MODULE__, :ready},
    async: true

  def ready(_store), do: :ok
end
