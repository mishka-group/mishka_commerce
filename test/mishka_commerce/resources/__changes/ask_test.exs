# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Changes.AskTest do
  use MishkaCommerce.Test.Case, async: true

  alias Ash.Changeset
  alias MishkaCommerce.Events
  alias MishkaCommerce.Resources.Changes.Ask

  @keeper ["admin:dashboard:commerce:settings"]
  @pause [question: Events.store_before_pause(), payload: :store, on: :state]

  defp opened, do: world() |> store(:kiln) |> person(:keeper, @keeper)

  test "a change that names no question, no payload or no field does not compile" do
    assert {:ok, @pause} = Ask.init(@pause)
    assert {:error, _sentence} = Ask.init(Keyword.put(@pause, :question, "commerce:store:before"))
    assert {:error, _sentence} = Ask.init(Keyword.put(@pause, :question, Events.store_paused()))
    assert {:error, _sentence} = Ask.init(Keyword.delete(@pause, :payload))
    assert {:error, _sentence} = Ask.init(Keyword.delete(@pause, :on))
  end

  test "the plugin is given the record, and its refusal stands at the field" do
    test = self()

    world =
      opened()
      |> answer(Events.store_before_pause(), fn payload ->
        send(test, {:asked, payload.store.id})
        {:refuse, "A sale is on."}
      end)
      |> act("pauses the store", &MishkaCommerce.pause_store(profile(&1), as(&1)))
      |> assert_refused("A sale is on.")

    %{id: id} = profile(world)
    assert_received {:asked, ^id}
    assert {:error, %{errors: [%{fields: [:state]}]}} = world.last
  end

  test "nobody is asked about an action that is refused already" do
    test = self()

    world =
      answer(opened(), Events.store_before_pause(), fn payload ->
        send(test, :asked)
        {:ok, payload}
      end)

    world
    |> act("pauses the store", &MishkaCommerce.pause_store(profile(&1), as(&1)))
    |> assert_ok()

    assert_received :asked

    world
    |> act("pauses it again", &MishkaCommerce.pause_store(profile(&1), as(&1)))
    |> assert_refused("The store is not open.")

    refute_received :asked
  end

  test "asked once for many, the actions that follow with its context ask nothing" do
    world = opened()
    %{site_id: site_id} = store = profile(world)
    assert {:ok, context} = Ask.ask(@pause[:question], %{store: store}, site_id, :state)

    changeset = store |> Changeset.new() |> Changeset.set_context(context)
    assert Ask.change(changeset, @pause, %{actor: nil}).before_transaction == []

    other = [question: Events.store_before_create(), payload: :store, on: :state]
    assert [_asks] = Ask.change(changeset, other, %{actor: nil}).before_transaction
  end
end
