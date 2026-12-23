# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.KeepSellable do
  @moduledoc """
  Refuses a write that would leave a live product without what a buyer needs
  (`MishkaCommerce.Catalogue.Sellable`). It looks at the rows as they are at the end of the write, so it
  holds whatever the write changed.

  A product can lose its last photo without a write of its own: somebody throws the picture out of the library. It stays
  live, drawn as its tile (`MishkaCommerce.Catalogue.Look`), and a new price of it is not refused for that. A write that
  sets it live, or takes the last photo away itself, is.
  """

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Catalogue.{Photo, Sellable}

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_action(&Changeset.put_context(&1, :bare?, bare?(&1)))
    |> Changeset.after_action(fn
      %{context: %{bare?: bare?}}, %{status: :live} = product ->
        kept(
          product,
          product |> Sellable.missing() |> Enum.reject(&(bare? and &1[:field] == :photos))
        )

      _changeset, product ->
        {:ok, product}
    end)
  end

  defp bare?(%{data: %{status: :live, id: id, site_id: site_id}}) do
    not (Photo
         |> Ash.Query.filter(product_id == ^id)
         |> Ash.exists?(tenant: site_id, authorize?: false))
  end

  defp bare?(_not_live_yet), do: false

  defp kept(product, []), do: {:ok, product}

  defp kept(_product, missing),
    do: {:error, Ash.Error.to_error_class(Enum.map(missing, &InvalidAttribute.exception/1))}
end
