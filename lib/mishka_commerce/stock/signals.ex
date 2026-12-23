# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Signals do
  @moduledoc """
  What the stock says to the rest of the shop, after commit:

    * `commerce:stock:moved`, `%{move: move}`, for each line of the log;
    * `commerce:stock:ran_low` and `commerce:stock:came_back`, `%{variant_id:, product_id:, state:}`, once a
      crossing, for a live product;
    * `commerce:stock:back_for_buyer`, `%{request_id:, variant_id:}`, once a buyer who asked.

  `look/2` runs in the transaction that moved something. It asks in one query which of the variants stand
  elsewhere than their mark says and queues a job for those alone, which Oban runs once the transaction
  is through. So a sale that crosses no line costs one query and no job.

  It also has the products of the variants keep whether they are sold out (`MishkaCommerce.Catalogue.OnSale`), so whatever
  moved units calls it once, last. A checkout's hold moves no mark and calls `OnSale` itself.
  """

  require Ash.Query

  alias MishkaCommerce.Catalogue.OnSale
  alias MishkaCommerce.Stock.StockMark

  @doc "Queues the look at every variant that crossed a line, and sets their products right."
  @spec look([String.t()], String.t()) :: :ok
  def look([], _site_id), do: :ok

  def look(variant_ids, site_id) do
    OnSale.of_variants(variant_ids, site_id)

    StockMark
    |> Ash.Query.filter(variant_id in ^variant_ids and state != now_state)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> case do
      [] -> :ok
      marks -> AshOban.run_triggers(marks, :look, tenant: site_id)
    end

    :ok
  end
end
