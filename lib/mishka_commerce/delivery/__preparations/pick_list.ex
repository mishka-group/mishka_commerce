# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Preparations.PickList do
  @moduledoc "Works the rows of `MishkaCommerce.Delivery.PickRow` out from the orders the actor may pack."

  use Ash.Resource.Preparation

  require Ash.Query

  alias MishkaCommerce.Delivery.{PickRow, ToSend}
  alias MishkaCommerce.Helpers.Reader

  @most 500

  @impl true
  def prepare(query, _opts, %{actor: actor}),
    do: Ash.DataLayer.Simple.set_data(query, if(actor, do: rows(actor), else: []))

  @doc "What `user` takes off the shelf for the orders to pack."
  @spec rows(map()) :: [struct()]
  def rows(%{site_id: site_id} = user) do
    ToSend
    |> Ash.Query.filter(^ToSend.to_ship())
    |> Ash.Query.sort(paid_at: :asc_nils_last)
    |> Ash.Query.limit(@most)
    |> Reader.over(site_id)
    |> Ash.Query.for_read(
      Reader.action(site_id, :read, :master_read),
      %{},
      Reader.opts(user)
    )
    |> Ash.Query.load(:to_pack)
    |> Ash.read!()
    |> summed()
  end

  defp summed(orders) do
    pieces =
      for %{site_id: site_id, to_pack: %{pieces: pieces}} = order <- orders,
          %{left: left} = piece when left > 0 <- pieces,
          do: {{site_id, piece.variant_id || piece.sku || piece.name}, order.id, piece}

    pieces
    |> Enum.group_by(&elem(&1, 0))
    |> Enum.map(fn {{site_id, _what}, [{_key, _id, first} | _more] = same} ->
      %{
        site_id: site_id,
        name: first.name,
        options: first.variant_name,
        sku: first.sku,
        look: first.look,
        pieces: Enum.sum_by(same, fn {_key, _id, piece} -> piece.left end),
        orders: same |> Enum.uniq_by(&elem(&1, 1)) |> length()
      }
    end)
    |> Enum.sort_by(&{String.downcase(&1.name), &1.options || "", &1.sku || ""})
    |> Enum.with_index(fn row, place ->
      struct!(PickRow, Map.merge(row, %{id: "#{row.site_id}-#{place}", place: place}))
    end)
  end
end
