# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Helpers.History do
  @moduledoc """
  What happened to a product, newest first: its own changes out of the store's history (`MishkaCommerce.EventLog`) and what
  moved its stock (`MishkaCommerce.Stock.StockMove`).

  The history is read as the system, for who may read products. The moves of the stock are read as the person, so who does
  not keep the stock sees none of them.
  """

  require Ash.Query

  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.EventLog
  alias MishkaCommerce.Helpers.Person

  @told [
    :create,
    :master_create,
    :duplicate,
    :update,
    :master_update,
    :set_language,
    :publish,
    :unpublish,
    :hide,
    :archive,
    :restore
  ]

  @typedoc """
  One thing that happened: `:product` with the action, or `:stock` with the kind of the move, how many units and of which
  variant. `by` is nothing for the system.
  """
  @type entry :: %{
          of: :product | :stock,
          id: String.t(),
          what: atom(),
          data: map(),
          by: Person.t() | nil,
          at: DateTime.t()
        }

  @doc "The last `count` things that happened to `product`, as `user` may see them."
  @spec last(Product.t(), map(), pos_integer()) :: [entry()]
  def last(product, user, count) do
    (changes(product, user, count) ++ moves(product, user, count))
    |> Enum.sort_by(& &1.at, {:desc, DateTime})
    |> Enum.take(count)
  end

  defp changes(%{id: id, site_id: site_id}, user, count) do
    events =
      EventLog
      |> Ash.Query.filter(site_id == ^site_id and record_id == ^id and resource == ^Product)
      |> Ash.Query.filter(action in ^@told)
      |> Ash.Query.sort(occurred_at: :desc, id: :desc)
      |> Ash.Query.limit(count)
      |> Ash.read!(authorize?: false)

    told = events |> Enum.map(&{&1.actor_id, site_id}) |> Person.told(user)

    Enum.map(
      events,
      &%{
        of: :product,
        id: &1.id,
        what: &1.action,
        data: &1.data,
        by: told[{&1.actor_id, site_id}],
        at: &1.occurred_at
      }
    )
  end

  defp moves(%{variants: variants, site_id: site_id}, user, count) do
    ids = Enum.map(variants, & &1.id)

    opts = [
      tenant: site_id,
      actor: user,
      query: [filter: [variant_id: [in: ids]]],
      page: [limit: count],
      load: [:location]
    ]

    case MishkaCommerce.list_stock_moves(%{}, opts) do
      {:ok, %{results: moves}} -> Enum.map(moves, &move(&1, variants))
      {:error, %Ash.Error.Forbidden{}} -> []
    end
  end

  defp move(%{variant_id: variant_id} = move, variants) do
    variant = Enum.find(variants, &(&1.id == variant_id))

    %{
      of: :stock,
      id: move.id,
      what: move.kind,
      data: %{
        units: move.quantity,
        variant: variant.listed.label,
        place: move.location.name,
        note: move.note
      },
      by: nil,
      at: move.inserted_at
    }
  end
end
