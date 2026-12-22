# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Buyers.SegmentWords do
  @moduledoc """
  A segment in words: its conditions, and, while its form is filled in, how many buyers fit. The pages that draw
  the form ask for the customers permission, so nobody without it reads a count.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Buyers.{SegmentFields, Segments}
  alias MishkaCommerce.Conditions
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerceWeb.Parts.Offers.Fields

  @doc "The fields a condition can look at, of the store the form is for."
  @spec fields(map()) :: [map()]
  def fields(state), do: state |> FormStore.store() |> SegmentFields.all()

  @doc "The conditions of a segment, each in words."
  @spec conditions(map()) :: [String.t()]
  def conditions(%{conditions: conditions, site_id: site_id}) do
    fields = SegmentFields.all(site_id)
    Enum.map(conditions, &SegmentFields.words(&1, fields))
  end

  @doc "The conditions as one line."
  @spec joined(map()) :: String.t()
  def joined(segment), do: segment |> conditions() |> Localized.list()

  @doc "Whether the form has conditions that can be counted."
  @spec counted?(map()) :: boolean()
  def counted?(state), do: match?({_conditions, _site_id}, asked(state))

  @doc "How many buyers fit the conditions of the form right now."
  @spec fits(map()) :: String.t()
  def fits(state) do
    case asked(state) do
      {conditions, site_id} -> conditions |> Segments.count(site_id) |> said()
      nil -> ""
    end
  end

  defp said(%{now: 0}),
    do: gettext("Nobody fits right now. The segment fills by itself when a buyer does.")

  defp said(%{now: now}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} buyer fits all of these conditions right now.}}
      *   {{{$count} buyers fit all of these conditions right now.}}\
      """,
      count: now
    )
  end

  defp asked(%{mode: :create} = state) do
    with site_id when is_binary(site_id) <- FormStore.store(state),
         [_ | _] = conditions <- Fields.value(state, :conditions),
         nil <- Conditions.problem(conditions, SegmentFields.all(site_id)) do
      {conditions, site_id}
    else
      _not_filled_in -> nil
    end
  end

  defp asked(_state), do: nil
end
