# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Samples do
  @moduledoc """
  The stock of a sample store (`MishkaCommerce.Dev.Samples`): its places, the units of each variant as the
  design shows them, the changes in its log and the batches on their way.

  The units come in as the store's first count, a third of what there is many of in the second place, and
  the changes of the design are written at their own time. A store with anything in its log is left as it is.
  """

  require Ash.Query

  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.Stock.{BackInStockRequest, Ledger, Places, Shelf, Signals, StockMove}
  alias MishkaCommerce.Store.Mailboxes

  @kinds %{
    "Received" => :received,
    "Damaged" => :damaged,
    "Counted" => :counted,
    "Gift or sample" => :gift
  }

  @doc "Fills the shelves of the store, once."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{site_id: site_id} = sample) do
    filled =
      if Ash.exists?(StockMove, tenant: site_id, authorize?: false),
        do: %{made: 0, kept: 1},
        else: fill(sample)

    sample.progress.("  -> #{sample.store.name}: stock, #{filled.made} variants filled")
    filled
  end

  defp fill(%{site_id: site_id} = sample) do
    %{"places" => places, "batches" => batches, "moves" => moves} = Samples.rows(sample, "stock")
    opts = [tenant: site_id, actor: sample.actor]
    ids = ids(site_id)
    back = places |> Enum.map(&place(&1, opts)) |> List.first()
    shop = Places.main(site_id)
    held = held(sample)

    {:ok, written} =
      Ash.transact([StockMove], fn ->
        for {sku, units} <- held,
            {place, some} <- spread(units - moved(moves, sku), shop, back),
            do: write(ids[sku], place, :start, some, nil, 200 * 1440, sample)

        moves
        |> Enum.sort_by(&(-&1["minutes_ago"]))
        |> Enum.each(
          &write(
            ids[&1["sku"]],
            shop.id,
            @kinds[&1["reason"]],
            &1["quantity"],
            &1["note"],
            &1["minutes_ago"],
            sample
          )
        )

        for {sku, units} <- held,
            over = units - moved(moves, sku),
            over < 0,
            do: write(ids[sku], shop.id, :counted, over, nil, 900, sample)

        length(held)
      end)

    Enum.each(batches, &batch(&1, ids, opts))
    Signals.look(Map.values(ids), site_id)
    wait(sample, ids)
    %{made: written, kept: 0}
  end

  defp wait(%{site_id: site_id} = sample, ids) do
    buyers = sample |> Samples.rows("customers") |> Enum.map(& &1["email"])
    left = left(Map.values(ids), site_id)

    for %{"variants" => variants} <- Samples.rows(sample, "products"),
        %{"sku" => sku, "waiting" => waiting} when waiting > 0 <- variants,
        id = ids[sku],
        Map.get(left, id, 0) <= 0,
        email <- Enum.take(buyers, waiting) do
      BackInStockRequest
      |> Ash.Changeset.for_create(
        :system_wait,
        %{
          variant_id: id,
          mailbox_id: Mailboxes.open(email, site_id).id,
          email: email,
          language: hd(sample.store.languages)
        },
        tenant: site_id,
        authorize?: false
      )
      |> Ash.create!()
    end
  end

  defp left(ids, site_id) do
    Shelf
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.load(:to_sell)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Map.new(&{&1.id, &1.to_sell})
  end

  defp ids(site_id) do
    Shelf
    |> Ash.Query.filter(product.count_stock and not is_set)
    |> Ash.Query.select([:id, :sku])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Map.new(&{&1.sku, &1.id})
  end

  defp held(sample) do
    ids = ids(sample.site_id)

    for %{"variants" => variants} <- Samples.rows(sample, "products"),
        %{"sku" => sku, "stock" => units} <- variants,
        is_map_key(ids, sku),
        do: {sku, units}
  end

  defp moved(moves, sku),
    do: Enum.sum_by(moves, &if(&1["sku"] == sku, do: &1["quantity"], else: 0))

  defp spread(units, _shop, _back) when units <= 0, do: []
  defp spread(units, shop, back) when is_nil(back) or units < 12, do: [{shop.id, units}]

  defp spread(units, shop, back),
    do: [{shop.id, units - div(units, 3)}, {back.id, div(units, 3)}]

  defp place(%{"name" => name, "note" => note}, opts),
    do: MishkaCommerce.add_place!(%{name: name, note: note}, opts)

  defp write(variant_id, place_id, kind, units, note, minutes_ago, sample) do
    entry = %{variant_id: variant_id, location_id: place_id, kind: kind, quantity: units}
    facts = %{actor_id: sample.actor.id, note: note, group_id: Ash.UUIDv7.generate()}

    with {:ok, [move]} <- Ledger.write([entry], facts, sample.site_id),
         do: Ash.Seed.update!(move, %{inserted_at: Samples.ago(sample, minutes_ago, :minute)})
  end

  defp batch(row, ids, opts) do
    lines =
      for %{"sku" => sku, "quantity" => units} <- row["lines"],
          do: %{variant_id: ids[sku], quantity: units}

    MishkaCommerce.expect_batch!(
      %{
        name: row["name"],
        supplier: row["supplier"],
        arrives_in: row["expected_in_days"],
        lines: lines
      },
      opts
    )
  end
end
