# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.Copied do
  @moduledoc """
  Fills a new draft with the rules of another discount of the store: the name with ", copy" after it, and a
  fresh code nobody can guess, never one worked out from the original's. The many codes and the uses are not copied.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Offers.{Codes, Discount}

  @kept [
    :kind,
    :automatic,
    :percent,
    :amount_minor,
    :buy_count,
    :get_count,
    :data,
    :currency,
    :cart_from_minor,
    :limit_total,
    :once_per_customer,
    :first_order_only,
    :together,
    :segment_id,
    :product_ids,
    :collection_ids
  ]

  @impl true
  def change(changeset, _opts, context) do
    changeset
    |> Changeset.before_action(&copied(&1, context.actor))
    |> Changeset.after_action(&coded/2)
  end

  defp copied(%{tenant: site_id} = changeset, actor) do
    id = Changeset.get_argument(changeset, :discount_id)

    case Ash.get(Discount, id, tenant: site_id, actor: actor) do
      {:ok, original} ->
        name = String.slice(original.name, 0, 45) <> ", " <> gettext("copy")

        changeset
        |> Changeset.force_change_attributes(Map.take(original, @kept))
        |> Changeset.force_change_attributes(%{name: String.slice(name, 0, 60), status: :draft})

      {:error, error} ->
        Changeset.add_error(changeset, error)
    end
  end

  defp coded(_changeset, %{automatic: false} = discount),
    do: with(:ok <- Codes.write([Codes.word()], discount), do: {:ok, discount})

  defp coded(_changeset, discount), do: {:ok, discount}
end
