# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.NeededTest do
  @moduledoc """
  A save that misses one thing says so of that one, and nothing of what is filled in. `MishkaCommerce.CodeDesignTest` keeps the
  list of fields that said it of all of them out of the code.
  """

  use MishkaCommerce.Test.Case, async: true

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.Consent
  alias MishkaCommerce.Catalogue.ProductText
  alias MishkaCommerce.Delivery.{Box, PickupPoint}

  setup do
    world = world() |> store(:kiln) |> person(:owner)
    %{world: world, new: &Changeset.for_create(&1, &2, &3, as(world))}
  end

  defp said_of(%{errors: errors}) do
    errors
    |> Enum.flat_map(&(Map.get(&1, :fields) || [Map.get(&1, :field)]))
    |> Enum.uniq()
    |> Enum.sort()
  end

  test "a box with no weight", %{new: new} do
    assert [:weight_grams] =
             said_of(new.(Box, :create, %{name: "Small", size: "20 × 15 × 10 cm"}))

    assert [:size, :weight_grams] = said_of(new.(Box, :create, %{name: "Small"}))
  end

  test "a pickup place with no hours", %{new: new} do
    facts = %{name: "The shop", address: "14 Clay Street"}
    assert [:hours] = said_of(new.(PickupPoint, :create, facts))
  end

  test "the words of a language that goes live with no address", %{new: new} do
    facts = %{product_id: Ash.UUIDv7.generate(), language: "es", name: "Taza", state: :live}
    assert [:slug] = said_of(new.(ProductText, :create, facts))
  end

  test "a store that opens with no address", %{world: world} do
    named = %{store(world).profile | legal_name: "Kiln Ltd", address: nil, state: :setting_up}

    for action <- [:open, :system_set_up],
        do: assert([:address] = said_of(Changeset.for_update(named, action, %{}, as(world))))
  end

  test "a yes with no words that were shown", %{new: new} do
    facts = %{customer_id: Ash.UUIDv7.generate(), kind: :email, source: :checkout}
    assert [:text_shown] = said_of(new.(Consent, :system_give, facts))
  end
end
