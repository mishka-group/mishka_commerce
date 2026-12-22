# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Validations.Free do
  @moduledoc """
  Refuses to put away or delete a product that something needs: `from: :sets`, a set that has it as a
  part; `from: :all`, that or a holder of one of its variants, such as an open order
  (`MishkaCommerce.Catalogue.Holds`).
  """

  use Ash.Resource.Validation

  require Ash.Query

  alias MishkaCommerce.Catalogue.Content.Variants
  alias MishkaCommerce.Catalogue.{Holds, Variant}

  @impl true
  def init(opts) do
    case opts[:from] in [:sets, :all] do
      true -> {:ok, opts}
      false -> {:error, "Free needs from: :sets or :all"}
    end
  end

  @impl true
  def validate(%{data: product} = changeset, opts, _context) do
    ids = variants(product)

    with false <- Variants.in_a_set?(ids, product.site_id),
         :ok <- held(opts[:from], ids, product.site_id, changeset.context) do
      :ok
    else
      true -> {:error, field: :status, message: Variants.in_a_set()}
      {:refuse, sentence} -> {:error, field: :status, message: sentence}
    end
  end

  defp variants(%{id: id, site_id: site_id}) do
    Variant
    |> Ash.Query.filter(product_id == ^id)
    |> Ash.Query.select([:id])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(& &1.id)
  end

  defp held(:sets, _ids, _site_id, _context), do: :ok

  defp held(:all, ids, site_id, context),
    do: Holds.free(ids, site_id, Map.get(context, :holders, []))
end
