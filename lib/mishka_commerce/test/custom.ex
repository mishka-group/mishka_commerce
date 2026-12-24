# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Custom do
  @moduledoc """
  The verbs of the custom fields for a test that is a pipe (`MishkaCommerce.Test.World`):

      import MishkaCommerce.Test.Custom

      world()
      |> store(:kiln)
      |> person(:owner)
      |> field(:glaze, kind: "choice", choices: ["Oat", "Moss"])
      |> live(:mug)
      |> fills(:mug, %{"custom.glaze" => "Oat"})

  A field is a product's unless `record:` says another, and is called by the word it is kept under.
  """

  import MishkaCommerce.Test.World

  alias MishkaCommerce.Custom.Carriers
  alias MishkaCommerce.Test.World

  @doc "A field of the store, kept under `name`."
  @spec field(World.t(), atom(), keyword()) :: World.t()
  def field(world, name, facts \\ []) do
    facts = Map.merge(%{record: :product, name: called(name)}, Map.new(facts))
    field = MishkaCommerce.add_field!(facts, tenant: site_id(world), authorize?: false)
    thing(world, name, field)
  end

  @doc "A record type of the store, kept under `name`, with one text field unless `fields:` says more."
  @spec record_type(World.t(), atom(), keyword()) :: World.t()
  def record_type(world, name, facts \\ []) do
    facts =
      Map.merge(%{name: called(name), fields: [%{name: "Notes", kind: "text"}]}, Map.new(facts))

    type = MishkaCommerce.add_record_type!(facts, tenant: site_id(world), authorize?: false)
    thing(world, name, type)
  end

  @doc "A record of the type `of`, kept under `name`."
  @spec type_record(World.t(), atom(), atom(), map()) :: World.t()
  def type_record(world, name, of, values \\ %{}) do
    facts = %{type_id: thing(world, of).id, name: called(name), values: values}
    record = MishkaCommerce.add_type_record!(facts, tenant: site_id(world), authorize?: false)
    thing(world, name, record)
  end

  @doc "The person writes `custom` in the fields of the record kept under `name`. The answer is the last one."
  @spec fills(World.t(), atom(), map()) :: World.t()
  def fills(world, name, custom) do
    act(world, "fills in the fields of #{name}", fn world ->
      world
      |> thing(name)
      |> Ash.Changeset.for_update(:save_fields, %{custom: custom}, as(world))
      |> Ash.update()
    end)
  end

  @doc "What the record kept under `name` has in its fields now."
  @spec custom(World.t(), atom(), atom()) :: map()
  def custom(world, name, record \\ :product) do
    record
    |> Carriers.resource()
    |> Ash.get!(thing(world, name).id, tenant: site_id(world), authorize?: false)
    |> Map.fetch!(:custom)
  end

  defp called(name), do: name |> to_string() |> String.replace("_", " ") |> String.capitalize()
end
