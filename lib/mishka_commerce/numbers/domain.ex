# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Domain do
  @moduledoc """
  The numbers area's part of the domain (`MishkaCommerce`): its resources, their code interface and their
  JSON:API routes. Pages read them through `MishkaCommerce.Numbers`.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Numbers.DayTotal
    resource MishkaCommerce.Numbers.HourTotal
  end
end
