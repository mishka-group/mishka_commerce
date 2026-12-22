# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.VoucherTest do
  use MishkaCommerce.Test.ProductKindCase,
    plugin: MishkaCommerce.Test.Kinds.Voucher,
    product_data: %{"valid_months" => 6},
    async: true
end
