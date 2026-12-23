# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Validations.NeverWider do
  @moduledoc """
  A discount never widens by itself. With no product and no collection it is for everything, and with no segment for
  everybody, so once all it was for is deleted a save that leaves nothing there is refused, until the seller picks something
  else or asks for everything (`for_everything`, `for_everybody`).

  What is still there can be let go: that is a choice.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Offers

  @impl true
  def validate(%{data: discount} = changeset, _opts, _context) do
    cond do
      left_open?(changeset, :for_everything, [:collection_ids, :product_ids]) and
          Offers.lost(discount).what? ->
        {:error,
         field: Enum.find([:collection_ids, :product_ids], &(Map.get(discount, &1) != [])),
         message:
           dgettext_noop(
             "errors",
             "What it was for is deleted. Pick something else, or turn on \"For everything you sell\"."
           )}

      left_open?(changeset, :for_everybody, [:segment_id]) and Offers.lost(discount).who? ->
        {:error,
         field: :segment_id,
         message:
           dgettext_noop(
             "errors",
             "The segment it was for is deleted. Pick another one, or turn on \"For every buyer\"."
           )}

      true ->
        :ok
    end
  end

  defp left_open?(changeset, asked, fields) do
    not Changeset.get_argument(changeset, asked) and
      Enum.all?(fields, &(Changeset.get_attribute(changeset, &1) in [nil, []]))
  end
end
