# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.SaveContent do
  @moduledoc """
  Writes the parts of a product with the product (`MishkaCommerce.Catalogue.Content`): the plan is made
  and checked before the product's own row is written, and carried out after it, in one transaction. A
  set that follows its parts gets its price at the end, and so does each set one of the variants is in
  (`MishkaCommerce.Catalogue.SetPrice`). Last comes what the product keeps of its variants
  (`MishkaCommerce.Catalogue.OnSale`).
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Catalogue.{Content, Kinds, OnSale, SetPrice}

  @impl true
  def change(changeset, _opts, context) do
    changeset
    |> named()
    |> Changeset.before_action(&plan/1)
    |> Changeset.after_action(&write(&1, &2, context))
  end

  # The parts are checked against the product's id before its row is there.
  defp named(%{action_type: :create} = changeset),
    do: Changeset.force_change_attribute(changeset, :id, Ash.UUIDv7.generate())

  defp named(changeset), do: changeset

  defp plan(changeset) do
    with {:ok, changeset} <- with_kind(changeset),
         facts = facts(changeset),
         :ok <- facts.given |> parts() |> OnSale.hold_parts(facts.site_id),
         {:ok, state} <- Content.plan(facts) do
      Changeset.put_context(changeset, :content, state)
    else
      {:error, errors} -> Changeset.add_error(changeset, errors)
    end
  end

  defp parts(%{parts: [_ | _] = parts}), do: Enum.map(parts, & &1.part_variant_id)
  defp parts(_no_set), do: []

  defp with_kind(changeset) do
    kind = Changeset.get_attribute(changeset, :kind)

    if Enum.any?([:kind, :kind_data], &Changeset.changing_attribute?(changeset, &1)) do
      case Kinds.cast(kind, :product, kind_data(changeset), site_id(changeset)) do
        {:ok, data} -> {:ok, Changeset.force_change_attribute(changeset, :kind_data, data)}
        {:error, message} -> {:error, field: :kind_data, message: message}
      end
    else
      {:ok, changeset}
    end
  end

  # A product that becomes another kind starts with nothing of the kind before.
  defp kind_data(changeset) do
    case Changeset.fetch_change(changeset, :kind_data) do
      {:ok, data} -> data
      :error -> %{}
    end
  end

  defp facts(%{action_type: type, data: product} = changeset) do
    %{
      id: Changeset.get_attribute(changeset, :id),
      site_id: site_id(changeset),
      kind: Changeset.get_attribute(changeset, :kind),
      kind_changed?: type == :update and Changeset.changing_attribute?(changeset, :kind),
      published?: product.published_at != nil,
      holders: Map.get(changeset.context, :holders, []),
      given: Changeset.get_argument(changeset, :content) || %{},
      new?: type == :create
    }
  end

  defp site_id(changeset), do: changeset.tenant || Changeset.get_attribute(changeset, :site_id)

  defp write(%{context: %{content: state}}, product, context) do
    opts = [
      tenant: product.site_id,
      actor: context.actor,
      authorize?: context.authorize?
    ]

    with {:ok, repriced} <- Content.write(state, opts),
         :ok <- SetPrice.follow(product, repriced, context.actor),
         :ok <- OnSale.of_products([product.id], product.site_id),
         do: {:ok, OnSale.fresh(product)}
  end
end
