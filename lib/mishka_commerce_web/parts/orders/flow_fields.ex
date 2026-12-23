# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.FlowFields do
  @moduledoc "What the form of a step asks (`MishkaCommerce.Orders.Fragments.FlowForm`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.{FormStore, Reader}
  alias MishkaCommerce.Orders.Flow
  alias MishkaCommerceWeb.Parts.Orders.FlowWords

  @doc "The steps a new one may come after: Paid and the later ones, without the last."
  @spec places(map()) :: [{String.t(), String.t()}]
  def places(%{current_user: user} = state) do
    case FormStore.store(state) do
      nil ->
        []

      site_id ->
        user
        |> Reader.acting(site_id)
        |> MishkaCommerce.flow_steps!()
        |> Enum.with_index(1)
        |> Enum.drop(1)
        |> Enum.drop(-1)
        |> Enum.map(fn {step, place} ->
          {gettext("{$place}. {$step}", place: FlowWords.number(place), step: step.label),
           step.key}
        end)
    end
  end

  @doc "Who can do a step, with the word a plugin gave this one."
  @spec teams(map()) :: [{String.t(), String.t()}]
  def teams(state) do
    own = List.wrap(FormStore.value(state, :who)) -- [""]
    for who <- Enum.uniq(Flow.teams() ++ own), do: {FlowWords.who(who), who}
  end

  @doc "Who reads the name, and what an empty one means."
  @spec name_help(map()) :: String.t()
  def name_help(%{mode: :update, form: %{data: %{first_label: "" <> first}}}) do
    gettext(
      "It first was {$name}. Left empty, it has that name again. The team reads it on the order, the buyer where they follow it.",
      name: first
    )
  end

  def name_help(_new),
    do: gettext("The team reads it on the order, the buyer where they follow it.")
end
