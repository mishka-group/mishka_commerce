# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.Picks do
  @moduledoc """
  The two searches of the product editor, a part of a set and a product to show beside: what is picked becomes a row, and
  the box is empty for the next one. What is typed and not picked is settled as in every form
  (`MishkaCommerceWeb.FormTemplates.TypedPick`).
  """

  use MishkaGervaz.Form.Web.Events.RelationHandler

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Product, Variant}
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Draft, Events, Held}

  @picks %{"add_part" => "parts", "add_related" => "related"}

  @impl true
  def handle("select", %{"filter" => box} = params, state, socket) when is_map_key(@picks, box) do
    list = @picks[box]
    {:noreply, cleared} = super("clear", %{"filter" => box}, state, socket)

    case row(list, params["id"] || params["value"], state) do
      nil -> {:noreply, cleared}
      row -> {:noreply, Events.answer(Draft.add(Draft.held(state), list, row), cleared)}
    end
  end

  def handle("close_dropdown", params, state, socket),
    do: {:noreply, TypedPick.close(params, state, socket)}

  def handle(action, params, state, socket), do: super(action, params, state, socket)

  defp row("parts", id, state) do
    with %{} = variant <- one(Variant, id, state), do: Draft.part_row(variant)
  end

  defp row("related", id, state) do
    with %{} = product <- one(Product, id, state), do: Draft.beside(product)
  end

  defp one(resource, id, %{current_user: user} = state) do
    case Ecto.UUID.cast(id) do
      {:ok, id} ->
        resource
        |> Ash.Query.filter(id == ^id)
        |> Ash.Query.load(:listed)
        |> Ash.read_one!(actor: user, tenant: Held.about(state).site_id)

      :error ->
        nil
    end
  end
end
