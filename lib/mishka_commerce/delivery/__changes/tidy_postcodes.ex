# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.TidyPostcodes do
  @moduledoc """
  Turns typed postcodes into a list of codes: parted at commas and new lines, in capitals, each once. What has no letter
  and no digit is left out: every postcode would begin with it.
  """

  use Ash.Resource.Change

  alias Ash.Changeset

  @impl true
  def change(changeset, _opts, _context) do
    case Changeset.fetch_change(changeset, :postcodes) do
      {:ok, typed} when is_list(typed) ->
        Changeset.force_change_attribute(changeset, :postcodes, tidy(typed))

      _as_it_was ->
        changeset
    end
  end

  @doc "The codes in what somebody typed."
  @spec tidy([String.t()]) :: [String.t()]
  def tidy(typed) do
    typed
    |> Enum.flat_map(&String.split(&1, [",", "\n", ";", "،"]))
    |> Enum.map(&(&1 |> String.split() |> Enum.join(" ") |> String.upcase()))
    |> Enum.filter(&(&1 =~ ~r/[[:alnum:]]/u))
    |> Enum.uniq()
  end
end
