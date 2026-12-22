# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.FastPostTest do
  use MishkaCommerce.Test.CarrierCase,
    plugin: MyShop.FastPost,
    ready: {__MODULE__, :ready},
    async: true

  def ready(_store), do: :ok
end
