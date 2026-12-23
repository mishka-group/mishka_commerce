# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.NotesTest do
  @moduledoc "A note on an order, and the colleagues it names."

  use MishkaCommerce.Test.Case, async: true

  require Ash.Query

  import MishkaCommerce.Test.Sales

  alias MishkaCmsCore.Notify.Notification

  @reads ["admin:dashboard:commerce:order"]

  setup do
    world = world() |> store(:kiln) |> person(:ada, @reads) |> person(:owner) |> sold(:sale)
    ada = world |> person(:ada) |> person()
    [handle | _host] = String.split(to_string(ada.email), "@")
    %{world: person(world, :owner), ada: ada, handle: handle}
  end

  defp notes(world, words) do
    act(world, "writes a note", fn world ->
      MishkaCommerce.note_on_order(thing(world, :sale).id, words, as(world))
    end)
  end

  defp told(user) do
    Notification
    |> Ash.Query.filter(user_id == ^user.id and type == "commerce:order:noted")
    |> Ash.read!(authorize?: false, tenant: user.site_id)
  end

  test "tells who it names, with the number and none of its words", context do
    %{world: world, ada: ada, handle: handle} = context
    world = notes(world, "@#{String.upcase(handle)}, is the vase ok?")
    assert %{kind: :note} = world |> history(:sale) |> List.last()
    assert [note] = told(ada)
    refute inspect(note) =~ "vase"
  end

  test "that names nobody of the team is not written", %{world: world} do
    world = notes(world, "@nobody-here look")
    assert Enum.join(refusal(world.last), " ") =~ "nobody-here"
    refute Enum.any?(history(world, :sale), &(&1.kind == :note))
  end

  test "with an email in it names nobody", %{world: world, ada: ada} do
    world = notes(world, "She wrote from mara@example.com")
    assert %{kind: :note} = world |> history(:sale) |> List.last()
    assert told(ada) == []
  end

  test "names nobody of another store", %{world: world} do
    other = world |> store(:tea) |> person(:ren, @reads)
    [handle | _host] = other |> person() |> Map.fetch!(:email) |> to_string() |> String.split("@")
    world = other |> store(:kiln) |> person(:owner) |> notes("@#{handle} hello")
    assert refusal(world.last)
  end
end
