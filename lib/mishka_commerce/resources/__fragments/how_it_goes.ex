# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Fragments.HowItGoes do
  @moduledoc """
  How often what a store offers is paid with and how often that fails, counted from the resource's `payments`: for a
  provider (`MishkaCommerce.Pay.Connection`) and for one of its ways (`MishkaCommerce.Pay.Way`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource

  aggregates do
    count :gone_through, :payments do
      public? true
      filter expr(status in [:paid, :partially_refunded, :refunded, :authorized])
    end

    count :failed, :payments do
      public? true
      filter expr(status == :failed)
    end
  end
end
