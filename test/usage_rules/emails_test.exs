# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.HowDoYouLikeItTest do
  use MishkaCommerce.Test.EmailCase, plugin: MyShop.HowDoYouLikeIt, async: true
end

defmodule MyShop.PointsTest do
  use MishkaCommerce.Test.EmailWordCase, plugin: MyShop.Points, async: true
end

defmodule MyShop.TextingTest do
  use MishkaCommerce.Test.EmailChannelCase, plugin: MyShop.Texting, async: true
end
